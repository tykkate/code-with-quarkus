# Quarkus CDC Application with Kafka, Debezium, and SQL Server - Setup Guide

## Overview

This is a **Change Data Capture (CDC) application** built with Quarkus that demonstrates the **outbox pattern** for reliable event publishing in microservices architectures.

### Architecture

```
┌─────────────────────────────────────────────────────────────┐
│  Quarkus Application                                         │
│  ┌───────────────────────────────────────────────────────┐ │
│  │ OutboxService: Publishes events to outbox table       │ │
│  │ (Local transaction - ACID guaranteed)                 │ │
│  └───────────────────────────────────────────────────────┘ │
└──────────────────────────┬────────────────────────────────┘
                           │ INSERT events
                           ▼
┌─────────────────────────────────────────────────────────────┐
│  SQL Server Database                                         │
│  ┌───────────────────────────────────────────────────────┐ │
│  │ outbox_event table:                                   │ │
│  │ - id (UUID): Unique event identifier                  │ │
│  │ - aggregatetype: Determines Kafka topic               │ │
│  │ - aggregateid: Message key for partition ordering     │ │
│  │ - type: Event type descriptor                         │ │
│  │ - payload: JSON event data                            │ │
│  │ - timestamp: Event creation time                      │ │
│  └───────────────────────────────────────────────────────┘ │
└──────────────────────────┬────────────────────────────────┘
                           │ Capture changes (CDC)
                           ▼
┌─────────────────────────────────────────────────────────────┐
│  Debezium SQL Server Connector                              │
│  (Watches outbox_event table for changes)                   │
└──────────────────────────┬────────────────────────────────┘
                           │ Publish events
                           ▼
┌─────────────────────────────────────────────────────────────┐
│  Apache Kafka                                                │
│  Topics: outbox.event.customers, outbox.event.orders, etc.  │
└──────────────────────────┬────────────────────────────────┘
                           │ Consume events
                           ▼
┌─────────────────────────────────────────────────────────────┐
│  Quarkus Application (ChangeEventHandler)                   │
│  ┌───────────────────────────────────────────────────────┐ │
│  │ Processes CDC events:                                 │ │
│  │ - Routes events by type                               │ │
│  │ - Updates local cache/state                           │ │
│  │ - Triggers business workflows                         │ │
│  └───────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────┘
```

## Key Concepts

### Outbox Pattern

The outbox pattern solves a critical problem in distributed systems: **ensuring event consistency**.

**Problem Without Outbox:**
```
1. Update database (transaction 1)
2. Publish to Kafka (transaction 2)
❌ If step 2 fails, event is lost or never published
❌ If crash between steps, inconsistency occurs
```

**Solution With Outbox:**
```
1. Update database AND write to outbox table (single ACID transaction)
2. Debezium reads from outbox table and publishes to Kafka
✅ Guarantees event will eventually be published
✅ No message loss or duplication
```

## Prerequisites

- **Docker & Docker Compose** (for running services)
- **Java 21+** (for compiling Quarkus app)
- **Maven 3.8.1+** (for building)
- **Git** (for cloning repository)

## Quick Start

### 0. Configure Environment Variables

Create a `.env` file from the provided template:

```bash
# Copy the template
cp .env.example .env

# Edit .env with your settings (optional - defaults are provided):
# - DB_EXTERNAL_PORT: 14330 (external port, change if conflicting with local SQL Server)
# - DB_SA_PASSWORD: Your SQL Server SA password
# - KAFKA_BOOTSTRAP_SERVERS: Kafka connection string
# - Other Debezium and application settings
```

**Note:** The default external port is **14330** to avoid conflicts with SQL Server running on the WSL Windows host. The internal container port remains 1433.

### 1. Start Infrastructure Services

```bash
# Navigate to project root
cd /home/jehu/repos/code-with-quarkus-1

# Start all services (SQL Server on external port 14330, Kafka, Debezium, Kafka UI)
docker-compose up -d

# Verify all services are running
docker-compose ps

# Check logs
docker-compose logs -f kafka
docker-compose logs -f sqlserver
docker-compose logs -f debezium-connect
```

**Expected Output:**
```
✓ sqlserver-cdc          Running
✓ zookeeper-cdc          Running
✓ kafka-cdc              Running
✓ kafka-ui               Running (accessible at http://localhost:8080)
✓ debezium-connect       Running
```

### 2. Set Up SQL Server Database

Wait for SQL Server to be healthy (check health status):

```bash
# Verify SQL Server is ready (using external port 14330)
docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd -S localhost \
  -U sa -P "YourStrong!Password123" -Q "SELECT 1"
```

Create the database and outbox table:

```bash
# Copy SQL setup script to container
docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd -S localhost \
  -U sa -P "YourStrong!Password123" -Q "CREATE DATABASE cdc_demo;"

# Create the outbox table
docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd -S localhost \
  -U sa -P "YourStrong!Password123" -d cdc_demo << 'EOF'
CREATE TABLE outbox_event (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    aggregatetype NVARCHAR(255) NOT NULL,
    aggregateid NVARCHAR(255) NOT NULL,
    type NVARCHAR(255) NOT NULL,
    payload NVARCHAR(MAX) NOT NULL,
    timestamp BIGINT NULL
);

CREATE INDEX idx_aggregatetype ON outbox_event(aggregatetype);
CREATE INDEX idx_aggregateid ON outbox_event(aggregateid);
EOF
```

**Alternative: Using SQL Server Management Studio (SSMS)**

```sql
-- Connect to: localhost,14330 (external port, not 1433!)
-- Username: sa
-- Password: YourStrong!Password123

CREATE DATABASE cdc_demo;

USE cdc_demo;

CREATE TABLE outbox_event (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY,
    aggregatetype NVARCHAR(255) NOT NULL,
    aggregateid NVARCHAR(255) NOT NULL,
    type NVARCHAR(255) NOT NULL,
    payload NVARCHAR(MAX) NOT NULL,
    timestamp BIGINT NULL
);

CREATE INDEX idx_aggregatetype ON outbox_event(aggregatetype);
CREATE INDEX idx_aggregateid ON outbox_event(aggregateid);

-- Enable CDC on database (optional, for Debezium if configured)
EXEC sys.sp_cdc_enable_db;
```

### 3. Deploy Debezium SQL Server Connector

Create the Debezium connector configuration:

```bash
# Create SQL Server CDC connector
curl -X POST http://localhost:8083/connectors \
  -H "Content-Type: application/json" \
  -d '{
    "name": "sqlserver-outbox-connector",
    "config": {
      "connector.class": "io.debezium.connector.sqlserver.SqlServerConnector",
      "database.server.name": "sqlserver",
      "database.hostname": "sqlserver-cdc",
      "database.port": 1433,
      "database.user": "sa",
      "database.password": "YourStrong!Password123",
      "database.dbname": "cdc_demo",
      "database.include.list": "cdc_demo",
      "table.include.list": "dbo.outbox_event",
      "schema.include.list": "dbo",
      "plugin.name": "pgoutput",
      "topic.prefix": "sqlserver",
      "transforms": "outbox",
      "transforms.outbox.type": "io.debezium.transforms.outbox.EventRouter",
      "transforms.outbox.route.topic.replacement": "outbox.event.${routedByValue}",
      "transforms.outbox.route.by.field": "aggregatetype",
      "transforms.outbox.table.fields.additional.placement": "type:header",
      "tasks.max": 1
    }
  }'

# Verify connector status
curl http://localhost:8083/connectors/sqlserver-outbox-connector/status | jq
```

### 4. Run the Quarkus Application

```bash
# Build the project (first time only)
./mvnw clean package -DskipTests

# Run in development mode (live reload enabled)
./mvnw quarkus:dev
```

**Expected Output:**
```
[io.quarkus] Quarkus 3.29.4 on JVM started in ...
[org.acme.MyMessagingApplication] ========== Quarkus CDC Application Starting ==========
[org.acme.MyMessagingApplication] Outbox pattern enabled: Events written to database, captured by Debezium, published to Kafka
[org.acme.MyMessagingApplication] Publishing sample events to outbox table...
[org.acme.MyMessagingApplication] Sample events published successfully
[org.acme.service.OutboxService] Event published to outbox: type=CREATED, aggregateType=customers, aggregateId=CUST-001
[org.acme.handler.ChangeEventHandler] Received CDC event - Type: CREATED, AggregateType: customers, AggregateId: CUST-001
```

## Monitoring & Debugging

### 1. Kafka UI Dashboard

Access Kafka UI to monitor topics and messages:
- **URL:** http://localhost:8080
- View topics, partitions, consumer groups, and messages in real-time

### 2. Monitor Database Changes

Check what events are in the outbox table:

```bash
docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd -S localhost \
  -U sa -P "YourStrong!Password123" -d cdc_demo \
  -Q "SELECT id, aggregatetype, aggregateid, type, timestamp FROM outbox_event;"
```

### 3. Check Debezium Connector Status

```bash
# List connectors
curl http://localhost:8083/connectors | jq

# Get connector status
curl http://localhost:8083/connectors/sqlserver-outbox-connector/status | jq

# View connector logs
docker-compose logs debezium-connect
```

### 4. Consume Messages from Kafka

```bash
# List topics
docker-compose exec kafka-cdc kafka-topics --list --bootstrap-server localhost:9092

# Consume messages from outbox.event.customers
docker-compose exec kafka-cdc kafka-console-consumer \
  --bootstrap-server localhost:9092 \
  --topic outbox.event.customers \
  --from-beginning

# Consume messages from outbox.event.orders
docker-compose exec kafka-cdc kafka-console-consumer \
  --bootstrap-server localhost:9092 \
  --topic outbox.event.orders \
  --from-beginning
```

### 5. View Application Logs

```bash
# Show logs with timestamps
docker-compose logs -t -f

# Show specific service logs
docker-compose logs -f quarkus
docker-compose logs -f debezium-connect
```

## Configuration Files

### application.properties

Located in `src/main/resources/application.properties`

**Key sections:**
- **Database Configuration:** SQL Server connection details
- **Hibernate ORM:** Entity mapping and schema generation
- **Kafka Configuration:** Bootstrap servers and broker settings
- **Messaging Configuration:** Incoming CDC event channels
- **Debezium Configuration:** CDC connector properties

### docker-compose.yml

Services included:
- **sqlserver-cdc:** SQL Server 2022 database
- **zookeeper-cdc:** Zookeeper coordination
- **kafka-cdc:** Apache Kafka broker
- **kafka-ui:** Web UI for Kafka monitoring
- **debezium-connect:** Kafka Connect with Debezium plugins

## Project Structure

```
src/main/java/org/acme/
├── MyMessagingApplication.java    # Main app - publishes sample events on startup
├── entity/
│   └── OutboxEvent.java          # Outbox table entity (ORM mapped)
├── service/
│   └── OutboxService.java        # Service to publish events to outbox
└── handler/
    └── ChangeEventHandler.java   # Consumes CDC events from Kafka

src/main/resources/
└── application.properties         # Configuration properties

docker-compose.yml                # Infrastructure services definition
```

## Common Tasks

### Add a New Event Type

1. **Publish event from your service:**
   ```java
   @Inject
   OutboxService outboxService;

   public void handleCustomerCreation(Customer customer) {
       String payload = outboxService.createPayload(
           "customerId", customer.getId(),
           "email", customer.getEmail(),
           "status", "ACTIVE"
       );
       outboxService.publishEvent("customers", customer.getId(), "CREATED", payload);
   }
   ```

2. **Handle event in ChangeEventHandler:**
   ```java
   private void handleCreatedEvent(String aggregateType, String aggregateId, JsonNode payload) {
       if ("customers".equals(aggregateType)) {
           // Process customer creation
           String email = payload.get("email").asText();
           // Send welcome email, update cache, etc.
       }
   }
   ```

### Query Outbox Table

```sql
-- View all events
SELECT * FROM outbox_event;

-- Count by event type
SELECT type, COUNT(*) as count
FROM outbox_event
GROUP BY type;

-- View recent events
SELECT TOP 10 * FROM outbox_event
ORDER BY timestamp DESC;

-- Delete processed events (caution: only after Debezium has published)
DELETE FROM outbox_event
WHERE timestamp < DATEADD(HOUR, -24, GETDATE());
```

## Troubleshooting

### Issue: "Port 1433 is already in use" or "Cannot bind to port"

**Cause:** WSL Windows host or local machine has SQL Server running on port 1433, causing conflict with the container.

**Solution:**
This is already handled by default configuration! The container exposes port **14330** (not 1433):
```yaml
# In docker-compose.yml:
ports:
  - "${DB_EXTERNAL_PORT:-14330}:1433"  # External:Internal
```

To use a different external port, edit `.env`:
```bash
# .env
DB_EXTERNAL_PORT=15330  # Use 15330 instead of 14330

# Restart containers
docker-compose down
docker-compose up -d
```

**Connection Details:**
- **From host/localhost:** `localhost:14330` (or your custom port)
- **From Quarkus app:** Automatically configured in `application.properties`
- **From SSMS or other tools:** `localhost,14330` (comma-separated in SQL Server format)

### Issue: "Cannot connect to SQL Server"
**Solution:**
```bash
# Verify SQL Server container is running
docker-compose ps sqlserver-cdc

# Check SQL Server logs
docker-compose logs sqlserver-cdc

# Verify connection using the external port (14330)
docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
  -S localhost -U sa -P "YourStrong!Password123" -Q "SELECT 1"

# Increase wait time if starting for first time
docker-compose up -d sqlserver-cdc
sleep 60  # Wait longer for first startup
```

### Issue: "Debezium connector not starting"
**Solution:**
```bash
# Check connector logs
docker-compose logs debezium-connect

# Verify SQL Server database exists
docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
  -S localhost -U sa -P "YourStrong!Password123" \
  -Q "SELECT * FROM sys.databases WHERE name='cdc_demo';"

# Recreate connector
curl -X DELETE http://localhost:8083/connectors/sqlserver-outbox-connector
# Then run the connector deployment again
```

### Issue: "No messages appearing in Kafka topics"
**Solution:**
1. Verify events are in the outbox table:
   ```bash
   docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
     -S localhost -U sa -P "YourStrong!Password123" -d cdc_demo \
     -Q "SELECT COUNT(*) FROM outbox_event;"
   ```

2. Check connector status for errors:
   ```bash
   curl http://localhost:8083/connectors/sqlserver-outbox-connector/status | jq '.connector.state'
   ```

3. View Debezium logs:
   ```bash
   docker-compose logs -f debezium-connect | grep -i error
   ```

### Issue: "Quarkus application won't start"
**Solution:**
```bash
# Verify Kafka is running
docker-compose exec kafka-cdc kafka-broker-api-versions --bootstrap-server localhost:9092

# Check application logs
./mvnw quarkus:dev -Dquarkus.log.level=DEBUG
```

## Production Deployment

### Pre-Production Checklist

- [ ] Change default database password in `application.properties`
- [ ] Set `quarkus.hibernate-orm.database.generation=validate` (don't auto-create schema)
- [ ] Enable SSL/TLS for Kafka and database connections
- [ ] Configure Debezium with persistent storage for offsets
- [ ] Set up monitoring/alerting for connector health
- [ ] Configure log aggregation (ELK, Datadog, etc.)
- [ ] Test disaster recovery/failover scenarios
- [ ] Performance test with production-like data volumes
- [ ] Set up backup strategy for outbox table

### Environment-Specific Configuration

Create profiles in `application.properties`:

```properties
# Development profile (default)
%dev.quarkus.datasource.jdbc.url=jdbc:sqlserver://localhost:1433;databaseName=cdc_demo;encrypt=false

# Production profile
%prod.quarkus.datasource.jdbc.url=jdbc:sqlserver://prod-sqlserver:1433;databaseName=cdc_prod;encrypt=true
%prod.quarkus.datasource.username=${DB_USERNAME}
%prod.quarkus.datasource.password=${DB_PASSWORD}
%prod.kafka.bootstrap.servers=${KAFKA_BROKERS}
```

Run with profile:
```bash
./mvnw quarkus:dev -Dquarkus.profile=prod
```

## Performance Tuning

### Database Connection Pool

```properties
# Increase for higher throughput
quarkus.datasource.jdbc.max-size=30
quarkus.datasource.jdbc.min-size=10
quarkus.datasource.jdbc.connection-timeout=30S
```

### Kafka Configuration

```properties
# Batch settings for throughput
mp.messaging.incoming.outbox-events.max.poll.records=500
mp.messaging.incoming.outbox-events.max.poll.interval.ms=300000

# Consumer group management
mp.messaging.incoming.outbox-events.session.timeout.ms=30000
mp.messaging.incoming.outbox-events.heartbeat.interval.ms=10000
```

### Debezium Connector

```json
{
  "tasks.max": 4,
  "poll.interval.ms": 1000,
  "batch.size": 2048,
  "snapshot.mode": "incremental"
}
```

## References

- [Debezium Outbox Pattern](https://debezium.io/documentation/reference/stable/transformations/outbox-event-router.html)
- [Quarkus Messaging with Kafka](https://quarkus.io/guides/kafka)
- [Quarkus Hibernate ORM with Panache](https://quarkus.io/guides/hibernate-orm-panache)
- [Debezium SQL Server Connector](https://debezium.io/documentation/reference/stable/connectors/sqlserver.html)
- [Apache Kafka Documentation](https://kafka.apache.org/documentation/)

## Support & Contributing

For issues, questions, or contributions:
1. Check the troubleshooting section above
2. Review application logs with debug level
3. Consult the referenced documentation
4. Open an issue with detailed logs and reproduction steps

---

**Last Updated:** 2025-11-21
**Application Version:** 1.0.0-SNAPSHOT
**Quarkus Version:** 3.29.4
