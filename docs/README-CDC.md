# Quarkus CDC Application with Kafka, Debezium, and SQL Server

A **production-ready Change Data Capture (CDC) application** demonstrating the **outbox pattern** for reliable event publishing in microservices architectures using Quarkus, Apache Kafka, Debezium, and SQL Server.

## What is CDC (Change Data Capture)?

Change Data Capture is a technique to track and capture changes made to data in a database, then publish those changes to downstream systems. This application uses **Debezium** to automatically detect changes and route them through **Kafka**.

## Key Features

✅ **Outbox Pattern**: Write events to database and Kafka atomically
✅ **SQL Server Integration**: Native CDC support with Debezium connector
✅ **Kafka Messaging**: Reliable event pub/sub with topic routing
✅ **Quarkus Native**: Optimized for cloud with GraalVM support
✅ **Docker Compose**: Complete local development stack
✅ **Production Ready**: Includes monitoring, error handling, and best practices

## Architecture Overview

```
Application → Outbox Table (SQL Server) → Debezium CDC → Kafka Topics → Event Handlers
```

**Benefits of Outbox Pattern:**
- **Atomicity**: Database writes and event publishing in single transaction
- **Reliability**: No event loss, guaranteed at-least-once delivery
- **Ordering**: Events ordered per aggregate by Kafka partitions
- **Decoupling**: Services don't need direct Kafka access

## Quick Start

### 1️⃣ Prerequisites

- **Docker & Docker Compose** - For infrastructure
- **Java 21+** - For Quarkus
- **Maven 3.8.1+** - For building
- **Git** - For repository

### 2️⃣ Configure Environment

Copy the example environment file and update with your values:

```bash
# Create .env file from template
cp .env.example .env

# Edit .env with your configuration (optional, defaults provided)
# - DB_EXTERNAL_PORT: 14330 (default, change if conflicting)
# - DB_SA_PASSWORD: Your SQL Server password
# - Other settings have sensible defaults
```

### 3️⃣ Start Infrastructure

```bash
# Start all services (SQL Server on 14330, Kafka, Debezium, etc.)
docker-compose up -d

# Verify services are running
docker-compose ps
```

### 4️⃣ Initialize Database

```bash
# Database schema is automatically initialized on first startup
# The container runs init-cdc-database.sql automatically

# To verify database setup, check logs:
docker-compose logs sql-server | grep "recovered"
```

### 5️⃣ Deploy Debezium Connector

```bash
curl -X POST http://localhost:8083/connectors \
  -H "Content-Type: application/json" \
  -d @debezium-connector-config.json
```

### 6️⃣ Run the Application

```bash
# Build (first time)
./mvnw clean package -DskipTests

# Run in dev mode (with live reload)
./mvnw quarkus:dev
```

**Expected Output:**
```
[io.quarkus] Quarkus 3.29.4 started in ...
[org.acme.MyMessagingApplication] Publishing sample events to outbox table...
[org.acme.handler.ChangeEventHandler] Received CDC event - Type: CREATED, AggregateType: customers
```

## 📊 Monitoring

### Kafka UI
Access the web dashboard to monitor topics and messages:
- **URL:** http://localhost:8080

### View Debezium Connector Status
```bash
curl http://localhost:8083/connectors/sqlserver-outbox-connector/status | jq
```

### Query Outbox Table
```bash
docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
  -S localhost -U sa -P "YourStrong!Password123" -d cdc_demo \
  -Q "SELECT * FROM outbox_event;"
```

### Consume Kafka Messages
```bash
docker-compose exec kafka-cdc kafka-console-consumer \
  --bootstrap-server localhost:9092 \
  --topic outbox.event.customers \
  --from-beginning
```

## 📁 Project Structure

```
src/main/java/org/acme/
├── MyMessagingApplication.java     # Main app (publishes sample events)
├── entity/OutboxEvent.java         # Outbox table entity
├── service/OutboxService.java      # Event publishing service
└── handler/ChangeEventHandler.java # CDC event consumption

src/main/resources/
└── application.properties           # Configuration

database/
└── init-cdc-database.sql           # SQL Server schema

docker-compose.yml                   # Infrastructure stack
debezium-connector-config.json       # Debezium configuration
quickstart.sh                        # Automated setup script
SETUP.md                             # Detailed setup guide
```

## 🚀 Publishing Events

### In Your Service

```java
@Inject
OutboxService outboxService;

public void handleCustomerCreation(Customer customer) {
    String payload = outboxService.createPayload(
        "customerId", customer.getId(),
        "email", customer.getEmail()
    );
    outboxService.publishEvent("customers", customer.getId(), "CREATED", payload);
}
```

### Events Flow to Kafka Topics

```
customers: CREATED → outbox.event.customers
orders: UPDATED   → outbox.event.orders
```

## 🛠️ Configuration

### Environment Variables

```bash
# Database
DATASOURCE_URL=jdbc:sqlserver://sqlserver:1433;databaseName=cdc_demo
DATASOURCE_USERNAME=sa
DATASOURCE_PASSWORD=YourStrong!Password123

# Kafka
KAFKA_BOOTSTRAP_SERVERS=kafka:9092
```

### Application Properties

Edit `src/main/resources/application.properties`:

```properties
# SQL Server
quarkus.datasource.jdbc.url=jdbc:sqlserver://localhost:1433;databaseName=cdc_demo
quarkus.datasource.username=sa
quarkus.datasource.password=YourStrong!Password123

# Kafka
kafka.bootstrap.servers=localhost:9092

# Hibernate
quarkus.hibernate-orm.database.generation=drop-and-create
```

## 📚 Full Documentation

For comprehensive setup, troubleshooting, and production deployment:

→ **[See SETUP.md](SETUP.md)** for detailed instructions

## 🧪 Testing

Run the application and observe:

1. Sample events published to outbox table (on startup)
2. Debezium captures changes immediately
3. Events routed to Kafka topics (`outbox.event.*`)
4. ChangeEventHandler processes events in real-time

**Console Output:**
```
Published to outbox: type=CREATED, aggregateType=customers, aggregateId=CUST-001
Received CDC event - Type: CREATED, AggregateType: customers, AggregateId: CUST-001
Processing CREATED event for customers with ID CUST-001
```

## 🔧 Common Tasks

### Add a New Event Type

1. Update `MyMessagingApplication.publishSampleEvents()`
2. Add handler in `ChangeEventHandler.handleEventByType()`
3. Run application (events will be published)

### Clean Up Kafka Topics

```bash
docker-compose exec kafka-cdc kafka-topics --delete \
  --bootstrap-server localhost:9092 \
  --topic outbox.event.customers
```

### Reset to Fresh State

```bash
# Stop and remove all containers and volumes
docker-compose down -v

# Start fresh
docker-compose up -d
```

## 🏭 Production Deployment

### Checklist

- [ ] Change default database password
- [ ] Enable SSL/TLS for connections
- [ ] Configure persistent volume for SQL Server data
- [ ] Set up monitoring and alerting
- [ ] Configure backups
- [ ] Load test with production data volumes
- [ ] Plan disaster recovery

### Environment Profiles

```properties
# Development (default)
%dev.quarkus.datasource.jdbc.url=jdbc:sqlserver://localhost:1433;...

# Production
%prod.quarkus.datasource.jdbc.url=jdbc:sqlserver://prod-server:1433;...
%prod.quarkus.datasource.username=${DB_USERNAME}
%prod.quarkus.datasource.password=${DB_PASSWORD}
```

Run with profile:
```bash
./mvnw quarkus:dev -Dquarkus.profile=prod
```

## 📖 Related Guides

- [Debezium Outbox Pattern Documentation](https://debezium.io/documentation/reference/3.2/transformations/outbox-event-router.html)
- [Quarkus Kafka Guide](https://quarkus.io/guides/kafka)
- [Quarkus Hibernate ORM Panache](https://quarkus.io/guides/hibernate-orm-panache)
- [Debezium SQL Server Connector](https://debezium.io/documentation/reference/stable/connectors/sqlserver.html)
- [Apache Kafka Documentation](https://kafka.apache.org/documentation/)

## 📝 License

This project is provided as-is for educational and development purposes.

## 🤝 Support

For issues or questions:
1. Check [SETUP.md](SETUP.md) troubleshooting section
2. Review application logs: `docker-compose logs -f`
3. Check connector status: `curl http://localhost:8083/connectors`

---

**Last Updated:** November 21, 2025
**Quarkus Version:** 3.29.4
**Java Version:** 21+
