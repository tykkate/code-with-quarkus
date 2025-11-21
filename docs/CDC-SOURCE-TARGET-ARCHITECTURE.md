# CDC Source-to-Target Replication Architecture

## Overview

This document describes the **Option 3** implementation: **Two-Database CDC Replication with Analytics Target**

The application now supports replicating business tables (customers, orders) from the source database (`cdc_demo`) to a target analytics database (`analytics_db`) on the same SQL Server instance.

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         SQL Server Instance                                  │
│                                                                              │
│  ┌──────────────────────────────┐   ┌──────────────────────────────┐       │
│  │  Source Database: cdc_demo   │   │ Target DB: analytics_db      │       │
│  │                              │   │                              │       │
│  │ Tables:                      │   │ Tables:                      │       │
│  │ ├── outbox_event (outbox)   │   │ ├── customers (replicated)  │       │
│  │ ├── customers (source)       │   │ ├── orders (replicated)     │       │
│  │ └── orders (source)          │   │ └── cdc_sync_log            │       │
│  │                              │   │                              │       │
│  └──────────────┬───────────────┘   └──────────────┬──────────────┘       │
│                 │                                   ▲                       │
│                 │ (Port 1433)                       │ (Port 1433)          │
└─────────────────┼───────────────────────────────────┼──────────────────────┘
                  │                                   │
                  ▼                                   │
         ┌────────────────────┐                      │
         │ Debezium Connectors│                      │
         │                    │                      │
         │ 1. outbox-connector│──► Kafka Topics:     │
         │    (events)        │    outbox.event.*    │
         │                    │                      │
         │ 2. source-connector│──► Kafka Topics:     │
         │    (tables)        │    sqlserver.source.* ─┐
         └────────────────────┘                      │
                                                     ▼
                              ┌──────────────────────────────────┐
                              │      Apache Kafka Topics         │
                              │                                  │
                              │ ├── outbox.event.customers      │
                              │ ├── outbox.event.orders         │
                              │ ├── sqlserver.source.cdc_demo... │
                              │ │   dbo.customers              │
                              │ └── sqlserver.source.cdc_demo... │
                              │     dbo.orders                 │
                              └──────┬──────────────────────────┘
                                     │
                 ┌───────────────────┼───────────────────┐
                 ▼                   ▼                   ▼
        ┌─────────────────┐  ┌─────────────────┐  ┌──────────────┐
        │ChangeEventHandler│  │TargetEventHandler│  │(Future)Other│
        │                 │  │                 │  │  Handlers   │
        │ Processes:      │  │ Persists to:    │  │             │
        │ - Outbox events │  │ - analytics_db  │  │             │
        │ - Logs events   │  │ - customers     │  │             │
        │ - Routes by type│  │ - orders        │  │             │
        │                 │  │ - sync log      │  │             │
        └─────────────────┘  └─────────────────┘  └──────────────┘
         (Event Audit Trail)  (Business Analytics) (Extensible)
```

## Data Flow

### Path 1: Event-Driven Outbox Pattern
```
Application → outbox_event (cdc_demo)
    ↓
Debezium (outbox-connector)
    ↓
Kafka: outbox.event.* topics
    ↓
ChangeEventHandler (in-memory processing, logging)
```

### Path 2: Source Table Replication
```
customers/orders (cdc_demo)
    ↓
Debezium (source-connector)
    ↓
Kafka: sqlserver.source.cdc_demo.dbo.*
    ↓
TargetEventHandler (persists to analytics_db)
    ↓
Replicated customers/orders in analytics_db
```

## Databases

### Source Database: `cdc_demo`
- **Purpose:** Application source of truth
- **Location:** SQL Server (port 1433 internal, 14330 external)
- **Tables:**
  - `outbox_event`: Events for async processing
  - `customers`: Customer master data
  - `orders`: Order master data

### Target Database: `analytics_db`
- **Purpose:** Analytics, reporting, failover
- **Location:** Same SQL Server instance
- **Tables:**
  - `customers`: Replicated from cdc_demo
  - `orders`: Replicated from cdc_demo
  - `cdc_sync_log`: Tracking CDC operations
- **Key Columns:** `last_synced_at` tracks when each record was last updated from CDC

## Debezium Connectors

### 1. Outbox Connector (`sqlserver-outbox-connector`)
- **File:** `debezium-connector-config.json`
- **Source:** `dbo.outbox_event` in `cdc_demo`
- **Topic Routing:** Uses EventRouter transform
- **Output Topics:** `outbox.event.customers`, `outbox.event.orders`
- **Consumer:** `ChangeEventHandler`

```json
{
  "table.include.list": "dbo.outbox_event",
  "transforms": "outbox",
  "transforms.outbox.type": "io.debezium.transforms.outbox.EventRouter",
  "transforms.outbox.route.topic.replacement": "outbox.event.${routedByValue}"
}
```

### 2. Source CDC Connector (`sqlserver-cdc-source-connector`)
- **File:** `debezium-source-connector-config.json`
- **Source:** `dbo.customers`, `dbo.orders` in `cdc_demo`
- **Output Topics:**
  - `sqlserver.source.cdc_demo.dbo.customers`
  - `sqlserver.source.cdc_demo.dbo.orders`
- **Consumer:** `TargetEventHandler`

```json
{
  "table.include.list": "dbo.customers,dbo.orders",
  "topic.prefix": "sqlserver.source"
}
```

## Message Channels (Quarkus)

### Incoming: `outbox-events`
- **Topic Pattern:** `outbox.event.*`
- **Consumer Group:** `cdc-consumer-group`
- **Handler:** `ChangeEventHandler`
- **Configuration:**
  ```properties
  mp.messaging.incoming.outbox-events.topic=outbox.event.*
  mp.messaging.incoming.outbox-events.group.id=cdc-consumer-group
  ```

### Incoming: `source-cdc-events`
- **Topic Pattern:** `sqlserver.source.cdc_demo.dbo.*`
- **Consumer Group:** `target-sync-consumer-group`
- **Handler:** `TargetEventHandler`
- **Configuration:**
  ```properties
  mp.messaging.incoming.source-cdc-events.topic=sqlserver.source.cdc_demo.dbo.*
  mp.messaging.incoming.source-cdc-events.group.id=target-sync-consumer-group
  ```

## Event Handlers

### ChangeEventHandler
- **File:** `src/main/java/org/acme/handler/ChangeEventHandler.java`
- **Purpose:** Process outbox events
- **Operations:** Routes CREATED, UPDATED, DELETED events
- **Output:** Logs events (no persistence to DB)
- **Extensible:** Implement business logic in handler methods

```java
@Incoming("outbox-events")
@Blocking
public void handleChangeEvent(String event) {
    // Route to CREATED, UPDATED, DELETED handlers
}
```

### TargetEventHandler
- **File:** `src/main/java/org/acme/handler/TargetEventHandler.java`
- **Purpose:** Replicate tables to analytics_db
- **Operations:** INSERT, UPDATE, DELETE to target tables
- **Transaction:** `@Transactional` ensures ACID compliance
- **Supported Tables:** Customers, Orders

```java
@Incoming("source-cdc-events")
@Blocking
@Transactional
public void handleCDCEvent(String event) {
    // Persist INSERT/UPDATE/DELETE to analytics_db
}
```

## Setup Instructions

### 1. Create Target Database

```bash
# Execute the initialization script
docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
  -S localhost -U sa -P "YourStrong!Password123" \
  -i /database/init-target-analytics-db.sql
```

Or manually:
```sql
-- Connect to SQL Server with sa account
-- Then run script from: database/init-target-analytics-db.sql
```

### 2. Deploy Debezium Connectors

```bash
# Deploy outbox connector (already existing)
curl -X POST http://localhost:8083/connectors \
  -H "Content-Type: application/json" \
  -d @debezium-connector-config.json

# Deploy source CDC connector (NEW)
curl -X POST http://localhost:8083/connectors \
  -H "Content-Type: application/json" \
  -d @debezium-source-connector-config.json
```

### 3. Verify Connectors

```bash
# Check both connectors are running
curl http://localhost:8083/connectors

# Expected response:
# ["sqlserver-outbox-connector", "sqlserver-cdc-source-connector"]

# Check source connector status
curl http://localhost:8083/connectors/sqlserver-cdc-source-connector/status | jq
```

### 4. Start Application

```bash
# Build
./mvnw clean package -DskipTests

# Run
./mvnw quarkus:dev
```

### 5. Verify Replication

```bash
# Check source table (cdc_demo)
docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
  -S localhost -U sa -P "YourStrong!Password123" \
  -d cdc_demo \
  -Q "SELECT * FROM customers;"

# Check replicated table (analytics_db)
docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
  -S localhost -U sa -P "YourStrong!Password123" \
  -d analytics_db \
  -Q "SELECT * FROM customers;"

# Check sync log
docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
  -S localhost -U sa -P "YourStrong!Password123" \
  -d analytics_db \
  -Q "SELECT * FROM cdc_sync_log;"
```

## Configuration Files

### application.properties
```properties
# Source database (cdc_demo)
quarkus.datasource.jdbc.url=jdbc:sqlserver://localhost:14330;databaseName=cdc_demo
quarkus.datasource.username=sa
quarkus.datasource.password=YourStrong!Password123

# Target database (analytics_db)
quarkus.datasource.target.jdbc.url=jdbc:sqlserver://localhost:14330;databaseName=analytics_db
quarkus.datasource.target.username=sa
quarkus.datasource.target.password=YourStrong!Password123

# Messaging channels
mp.messaging.incoming.outbox-events.topic=outbox.event.*
mp.messaging.incoming.source-cdc-events.topic=sqlserver.source.cdc_demo.dbo.*
```

### .env
```dotenv
DB_EXTERNAL_PORT=14330
DB_SA_PASSWORD=YourStrong!Password123
TARGET_DB_HOST=sqlserver-cdc
TARGET_DB_PORT=1433
TARGET_DB_NAME=analytics_db
TARGET_DB_USERNAME=sa
TARGET_DB_PASSWORD=YourStrong!Password123
```

## Data Synchronization

### What Gets Replicated?
- ✅ INSERT operations: New records added to analytics_db
- ✅ UPDATE operations: Records updated in analytics_db with latest values
- ✅ DELETE operations: Records removed from analytics_db
- ✅ Timestamps: `last_synced_at` tracks CDC sync time

### What Doesn't Get Replicated?
- ❌ Manual changes in analytics_db don't flow back to source
- ❌ Schema changes not tracked (schema changes require redeployment)
- ❌ Foreign key constraints validated at insert time only

### Monitoring Replication

```sql
-- Check sync lag
SELECT
    table_name,
    COUNT(*) as operations,
    MAX(sync_timestamp) as last_sync,
    MAX(processed_at) as last_processed
FROM analytics_db.dbo.cdc_sync_log
GROUP BY table_name;

-- Check data consistency
SELECT
    'customers' as table_name,
    COUNT(*) as source_count
FROM cdc_demo.dbo.customers
UNION ALL
SELECT
    'customers_target',
    COUNT(*)
FROM analytics_db.dbo.customers;
```

## Troubleshooting

### Issue: TargetEventHandler Not Processing Events

**Check:**
```bash
# Verify source connector is running
curl http://localhost:8083/connectors/sqlserver-cdc-source-connector/status | jq '.connector.state'

# Check Kafka topics exist
docker-compose exec kafka-cdc kafka-topics \
  --bootstrap-server localhost:9092 \
  --list | grep sqlserver.source
```

### Issue: Records Not Appearing in analytics_db

**Check:**
```bash
# View application logs
docker-compose logs -f quarkus | grep TargetEventHandler

# Verify connectivity to target database
docker-compose exec quarkus sqlcmd -S sqlserver-cdc -U sa -P YourStrong!Password123 -d analytics_db -Q "SELECT 1"

# Check for FK constraint violations
SELECT * FROM analytics_db.dbo.cdc_sync_log WHERE status = 'ERROR'
```

### Issue: Duplicate Records

**Solution:**
Kafka consumer groups have idempotent processing enabled (`enable.idempotence=true`). If duplicates occur:
```bash
# Reset consumer group offset (CAREFUL!)
kafka-consumer-groups --bootstrap-server localhost:9092 \
  --group target-sync-consumer-group \
  --reset-offsets --to-earliest --execute
```

## Performance Considerations

1. **Batch Size:** Default 2048 bytes, adjust in connector config for large payloads
2. **Poll Interval:** 1000ms (1 second) default
3. **Connection Pool:** 5-20 connections for datasources
4. **Indexes:** Created on frequently queried columns (email, status, etc.)

## Security Notes

1. **Passwords:** Store in `.env` file (not in version control)
2. **Network:** Keep SQL Server port internal (14330 external, 1433 internal)
3. **Credentials:** Use same SA account for simplicity; consider separate user in production
4. **Encryption:** Database connections use `encrypt=false` for dev (enable in prod)

## Next Steps

1. ✅ Two databases configured (source & target)
2. ✅ Debezium connectors deployed
3. ✅ Event handlers created
4. 🔄 **Next:** Add application business logic (insert/update records)
5. 🔄 **Next:** Add dashboard to visualize replication
6. 🔄 **Next:** Implement automatic failover to analytics_db if source fails
