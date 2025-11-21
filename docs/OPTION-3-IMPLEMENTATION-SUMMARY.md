# CDC Architecture Implementation Summary - Option 3

**Date:** November 21, 2025
**Status:** ✅ Complete
**Architecture:** Two-Database CDC Replication with Analytics Target

## What Was Implemented

### **Option 3: Second Database for Target Storage**

A complete source-to-target CDC replication system where business tables (customers, orders) from the source database (`cdc_demo`) are replicated to a target analytics database (`analytics_db`) on the same SQL Server instance.

## File Changes & Additions

### New Files Created

1. **`database/init-target-analytics-db.sql`**
   - Creates `analytics_db` on SQL Server
   - Tables: `customers`, `orders`, `cdc_sync_log`
   - Includes indexes and foreign keys
   - ~150 lines of SQL

2. **`debezium-source-connector-config.json`**
   - New Debezium connector for capturing source tables
   - Captures: `dbo.customers` and `dbo.orders` from `cdc_demo`
   - Topic routing: `sqlserver.source.cdc_demo.dbo.*`
   - No outbox transformation (direct table replication)

3. **`src/main/java/org/acme/handler/TargetEventHandler.java`**
   - New event handler for consuming Kafka source events
   - Persists CDC operations (INSERT/UPDATE/DELETE) to `analytics_db`
   - Handles both `customers` and `orders` tables
   - `@Transactional` for ACID compliance
   - ~200 lines of Java code

4. **`CDC-SOURCE-TARGET-ARCHITECTURE.md`**
   - Comprehensive architecture documentation
   - Data flow diagrams
   - Setup instructions
   - Configuration reference
   - Troubleshooting guide
   - ~400 lines of documentation

5. **`setup-source-target.sh`**
   - Automated setup script
   - Initializes both databases
   - Deploys both Debezium connectors
   - Verifies configuration
   - ~100 lines of bash

### Modified Files

1. **`src/main/resources/application.properties`**
   - Added target datasource configuration
   - Added `quarkus.datasource.target.*` properties for `analytics_db`
   - Added new messaging channel: `source-cdc-events`
   - Configuration for `sqlserver.source.cdc_demo.dbo.*` topics

2. **`.env`**
   - Added target database configuration variables
   - `TARGET_DB_HOST`, `TARGET_DB_PORT`, `TARGET_DB_NAME`
   - `TARGET_DB_USERNAME`, `TARGET_DB_PASSWORD`

3. **`.env.example`**
   - Added target database configuration template
   - Documentation for all new environment variables

## Architecture Overview

```
Source: cdc_demo.customers/orders
         ↓ (Debezium CDC)
    Kafka Topics
         ↓ (SmallRye Messaging)
TargetEventHandler
         ↓ (INSERT/UPDATE/DELETE)
Target: analytics_db.customers/orders
```

## Key Components

### Databases

| Database | Location | Purpose | Tables |
|----------|----------|---------|--------|
| `cdc_demo` | SQL Server:1433 | Source of truth | outbox_event, customers, orders |
| `analytics_db` | SQL Server:1433 | Analytics/Reporting | customers, orders, cdc_sync_log |

### Debezium Connectors

| Connector | Source | Output Topics | Handler |
|-----------|--------|----------------|---------|
| `sqlserver-outbox-connector` | outbox_event | outbox.event.* | ChangeEventHandler |
| `sqlserver-cdc-source-connector` | customers, orders | sqlserver.source.* | TargetEventHandler |

### Event Handlers

| Handler | Input Topic | Operations | Output |
|---------|------------|-----------|--------|
| ChangeEventHandler | outbox.event.* | Route events by type | Logging only |
| TargetEventHandler | sqlserver.source.* | INSERT/UPDATE/DELETE | Persists to analytics_db |

## Data Flow

### 1. Outbox Events (Original Pattern)
```
App → outbox_event → Debezium → outbox.event.* → ChangeEventHandler → Logs
```

### 2. Table Replication (New Option 3)
```
customers/orders → Debezium → sqlserver.source.* → TargetEventHandler → analytics_db
```

## Configuration

### application.properties
```properties
# Source database
quarkus.datasource.jdbc.url=jdbc:sqlserver://localhost:14330;databaseName=cdc_demo

# Target database
quarkus.datasource.target.jdbc.url=jdbc:sqlserver://localhost:14330;databaseName=analytics_db

# Messaging channels
mp.messaging.incoming.outbox-events.topic=outbox.event.*
mp.messaging.incoming.source-cdc-events.topic=sqlserver.source.cdc_demo.dbo.*
```

### .env
```dotenv
DB_EXTERNAL_PORT=14330
TARGET_DB_HOST=sqlserver-cdc
TARGET_DB_PORT=1433
TARGET_DB_NAME=analytics_db
```

## Setup Steps

1. **Initialize Databases**
   ```bash
   # Source database (existing)
   docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
     -S localhost -U sa -P "YourStrong!Password123" \
     -i /var/opt/mssql/init-cdc-database.sql

   # Target database (new)
   docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
     -S localhost -U sa -P "YourStrong!Password123" \
     -i /var/opt/mssql/init-target-analytics-db.sql
   ```

2. **Deploy Debezium Connectors**
   ```bash
   # Outbox connector
   curl -X POST http://localhost:8083/connectors \
     -H "Content-Type: application/json" \
     -d @debezium-connector-config.json

   # Source CDC connector (new)
   curl -X POST http://localhost:8083/connectors \
     -H "Content-Type: application/json" \
     -d @debezium-source-connector-config.json
   ```

3. **Run Application**
   ```bash
   ./mvnw quarkus:dev
   ```

4. **Verify Replication**
   ```bash
   # Query source
   docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
     -S localhost -U sa -P "YourStrong!Password123" \
     -d cdc_demo -Q "SELECT * FROM customers"

   # Query target
   docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
     -S localhost -U sa -P "YourStrong!Password123" \
     -d analytics_db -Q "SELECT * FROM customers"
   ```

## How TargetEventHandler Works

```java
@Incoming("source-cdc-events")           // Listen to Kafka
@Blocking                                 // Run on worker thread
@Transactional                           // Ensure ACID
public void handleCDCEvent(String event) {
    JsonNode node = objectMapper.readTree(event);

    String operation = node.get("op").asText();  // c/u/d (Create/Update/Delete)
    String table = extractTableName(node);

    if ("customers".equals(table)) {
        switch(operation) {
            case "c" -> INSERT into analytics_db.customers
            case "u" -> UPDATE analytics_db.customers
            case "d" -> DELETE from analytics_db.customers
        }
    }
    // Similar logic for orders table
}
```

## Kafka Topics

| Topic | Source | Format | Handler |
|-------|--------|--------|---------|
| `outbox.event.customers` | cdc_demo.outbox_event | Debezium CDC JSON | ChangeEventHandler |
| `outbox.event.orders` | cdc_demo.outbox_event | Debezium CDC JSON | ChangeEventHandler |
| `sqlserver.source.cdc_demo.dbo.customers` | cdc_demo.customers | Debezium CDC JSON | TargetEventHandler |
| `sqlserver.source.cdc_demo.dbo.orders` | cdc_demo.orders | Debezium CDC JSON | TargetEventHandler |

## Comparison: Option 3 vs Option 1

| Aspect | Option 1 | Option 3 |
|--------|----------|---------|
| **Target** | Event log table | Business tables replicas |
| **Database** | Same (cdc_demo) | Separate (analytics_db) |
| **Purpose** | Audit/compliance | Analytics/reporting |
| **Tables** | event_log | customers, orders |
| **Connectors** | 1 (outbox only) | 2 (outbox + source) |
| **Handlers** | 1 (ChangeEventHandler) | 2 (both handlers) |
| **Replication** | Events only | Full tables |

## Features

✅ **Two-way aware:** Source DB is primary, Target is read-only replica
✅ **Transactional:** All updates to analytics_db are ACID compliant
✅ **Extensible:** Easy to add more source tables
✅ **Monitorable:** cdc_sync_log tracks all CDC operations
✅ **Performant:** Indexes on frequently queried columns
✅ **Secure:** Passwords in .env (not in version control)

## Monitoring

### Check Connector Status
```bash
curl http://localhost:8083/connectors/sqlserver-cdc-source-connector/status | jq
```

### View Sync Log
```sql
SELECT * FROM analytics_db.dbo.cdc_sync_log
ORDER BY sync_timestamp DESC;
```

### Check Replication Lag
```sql
SELECT
    table_name,
    COUNT(*) as pending_operations,
    MAX(sync_timestamp) as last_sync
FROM analytics_db.dbo.cdc_sync_log
WHERE status = 'PENDING'
GROUP BY table_name;
```

## Production Considerations

1. **High Availability:** Consider replicating analytics_db to secondary SQL Server
2. **Monitoring:** Add alerts for sync lag > 5 minutes
3. **Backup:** Backup both databases independently
4. **Performance:** Monitor Kafka lag and query performance
5. **Security:** Use strong passwords and enable SQL Server encryption
6. **Scaling:** Consider separate consumer group for each target database if scaling

## What's Next?

1. ✅ Two-database CDC replication implemented
2. 🔄 **Option:** Add dashboard to visualize replication metrics
3. 🔄 **Option:** Implement automatic failover to analytics_db
4. 🔄 **Option:** Add data consistency validation queries
5. 🔄 **Option:** Extend to replicate additional tables

## Documentation Files

- 📄 `CDC-SOURCE-TARGET-ARCHITECTURE.md` - Detailed architecture documentation
- 📄 `setup-source-target.sh` - Automated setup script
- 📄 `database/init-target-analytics-db.sql` - Target database schema
- 📄 `debezium-source-connector-config.json` - Source table connector
- 📄 `src/main/java/org/acme/handler/TargetEventHandler.java` - Event persistence handler

## Summary

✨ **Option 3 is now fully implemented!**

You now have:
- ✅ Source database (cdc_demo) with business tables
- ✅ Target database (analytics_db) for analytics/reporting
- ✅ Debezium CDC replication for customers and orders
- ✅ TargetEventHandler to persist changes
- ✅ Comprehensive monitoring via cdc_sync_log
- ✅ Automated setup script
- ✅ Complete documentation

The system is ready for:
- Real-time data replication from source to target
- Analytics queries on the target database
- Audit trails via CDC sync log
- Extension to additional tables as needed
