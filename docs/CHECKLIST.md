# 🎯 Getting Started Checklist

## ✅ Pre-Implementation Checklist

- [ ] Docker is installed (`docker --version`)
- [ ] Docker Compose is installed (`docker-compose --version`)
- [ ] Java 21+ is installed (`java -version`)
- [ ] Maven is installed (`mvn --version`)
- [ ] Git is installed (`git --version`)

## 🚀 Quick Start (10 Minutes)

### Step 1: Review Documentation
- [ ] Read [README-CDC.md](README-CDC.md) overview (3 min)
- [ ] Understand the architecture diagram
- [ ] Review key features section

### Step 2: Start Infrastructure
- [ ] Run: `docker-compose up -d`
- [ ] Verify: `docker-compose ps`
- [ ] All containers should show "running" status

### Step 3: Initialize Database
- [ ] Create database and tables using commands in [SETUP.md](SETUP.md)
- [ ] Or run: `docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd ...`
- [ ] Verify table exists: Check with SQL query

### Step 4: Deploy Debezium Connector
- [ ] Run: `curl -X POST http://localhost:8083/connectors -H "Content-Type: application/json" -d @debezium-connector-config.json`
- [ ] Verify: `curl http://localhost:8083/connectors` should list the connector
- [ ] Check status: Connector state should be "RUNNING"

### Step 5: Run Quarkus Application
- [ ] Run: `./mvnw quarkus:dev`
- [ ] Wait for: "Quarkus 3.29.4 started in ..."
- [ ] Verify: See "Publishing sample events" in logs
- [ ] Verify: See "Received CDC event" in logs

## 📊 Verification Steps

### Service Health
- [ ] Kafka UI accessible at http://localhost:8080
- [ ] SQL Server responding: Port 1433
- [ ] Debezium REST API at http://localhost:8083
- [ ] Quarkus app responding at http://localhost:8080/q/health

### Data Flow
- [ ] Events visible in outbox table (SQL Server)
- [ ] Topics created in Kafka (outbox.event.*)
- [ ] Messages flowing through Kafka topics
- [ ] Application logs show event processing

### Console Output Example
```
[org.acme.MyMessagingApplication] Publishing sample events to outbox table...
[org.acme.service.OutboxService] Event published to outbox: type=CREATED, aggregateType=customers, aggregateId=CUST-001
[org.acme.handler.ChangeEventHandler] Received CDC event - Type: CREATED, AggregateType: customers, AggregateId: CUST-001
[org.acme.handler.ChangeEventHandler] Processing CREATED event for customers with ID CUST-001
```

## 🔍 Troubleshooting Checklist

### Container Issues
- [ ] Check logs: `docker-compose logs -f`
- [ ] Check health: `docker-compose ps` (all should be "running")
- [ ] Restart if needed: `docker-compose restart`
- [ ] Clear and restart: `docker-compose down -v && docker-compose up -d`

### Database Issues
- [ ] SQL Server ready: Check health in docker-compose
- [ ] Database exists: Query master database
- [ ] Table exists: Query information_schema
- [ ] Permissions: sa account has access

### Kafka Issues
- [ ] Topics created: `docker-compose exec kafka-cdc kafka-topics --list --bootstrap-server localhost:9092`
- [ ] Messages flowing: `docker-compose exec kafka-cdc kafka-console-consumer --bootstrap-server localhost:9092 --topic outbox.event.customers`
- [ ] Zookeeper healthy: Check docker-compose logs

### Application Issues
- [ ] Check logs: `./mvnw quarkus:dev` (look for errors)
- [ ] Database connection: Check application.properties credentials
- [ ] Kafka connection: Check bootstrap servers setting
- [ ] Dependencies: Run `./mvnw clean install`

## 📚 Next Steps

### For Learning
- [ ] Review [SETUP.md](SETUP.md) architecture section
- [ ] Understand [IMPLEMENTATION-SUMMARY.md](IMPLEMENTATION-SUMMARY.md)
- [ ] Read source code in `src/main/java/org/acme/`
- [ ] Study Debezium documentation links

### For Development
- [ ] Modify `MyMessagingApplication.publishSampleEvents()` to add custom events
- [ ] Add event handlers in `ChangeEventHandler.handleEventByType()`
- [ ] Create new entity classes in `src/main/java/org/acme/entity/`
- [ ] Test with `./mvnw quarkus:dev` (live reload enabled)

### For Production
- [ ] Read [SETUP.md](SETUP.md) "Production Deployment" section
- [ ] Update credentials in configuration files
- [ ] Configure persistent volumes
- [ ] Set up monitoring and alerting
- [ ] Plan backup strategy
- [ ] Test failover scenarios
- [ ] Create runbooks for operations

## 🎓 Learning Resources

### Official Documentation
- [Debezium Outbox Pattern](https://debezium.io/documentation/reference/3.2/transformations/outbox-event-router.html)
- [Quarkus Kafka Integration](https://quarkus.io/guides/kafka)
- [Quarkus Hibernate ORM](https://quarkus.io/guides/hibernate-orm-panache)
- [Apache Kafka Guide](https://kafka.apache.org/documentation/)

### In This Repository
- [README-CDC.md](README-CDC.md) - Quick overview
- [SETUP.md](SETUP.md) - Complete reference
- [IMPLEMENTATION-SUMMARY.md](IMPLEMENTATION-SUMMARY.md) - What was built
- [INDEX.md](INDEX.md) - Resource index

## 🆘 Getting Help

### If Something Goes Wrong

1. **Check the logs:**
   ```bash
   docker-compose logs -f  # See all container logs
   ./mvnw quarkus:dev 2>&1 | grep -i error  # See app errors
   ```

2. **Verify services are running:**
   ```bash
   docker-compose ps  # All should be "running"
   curl http://localhost:8083/connectors  # Check Debezium
   ```

3. **Check data flow:**
   ```bash
   # Verify data in database
   docker-compose exec sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
     -S localhost -U sa -P "YourStrong!Password123" -d cdc_demo \
     -Q "SELECT COUNT(*) FROM outbox_event;"

   # Check Kafka topics
   docker-compose exec kafka-cdc kafka-topics --list --bootstrap-server localhost:9092
   ```

4. **Review [SETUP.md](SETUP.md) troubleshooting section** - Has solutions for common issues

5. **Enable debug logging:**
   ```bash
   ./mvnw quarkus:dev -Dquarkus.log.level=DEBUG
   ```

## ✨ Success Indicators

You'll know everything is working when you see:

1. ✅ **Docker Services Running**
   ```bash
   $ docker-compose ps
   sqlserver-cdc         running
   kafka-cdc             running
   zookeeper-cdc         running
   debezium-connect      running
   kafka-ui              running
   ```

2. ✅ **Quarkus Application Started**
   ```
   [io.quarkus] Quarkus 3.29.4 started in ...
   [org.acme.MyMessagingApplication] Publishing sample events to outbox table...
   ```

3. ✅ **Events Published and Received**
   ```
   [org.acme.service.OutboxService] Event published to outbox: type=CREATED
   [org.acme.handler.ChangeEventHandler] Received CDC event - Type: CREATED
   ```

4. ✅ **Kafka UI Accessible**
   ```
   Open http://localhost:8080 and see topics and messages
   ```

5. ✅ **Database Events Visible**
   ```sql
   SELECT COUNT(*) FROM outbox_event;
   -- Should return > 0
   ```

## 🎉 You're Ready!

Once all items are checked:
- Infrastructure is running
- Application is deployed
- Events are flowing
- Monitoring dashboards work

You can now:
- Develop new event types
- Build event handlers
- Test the system
- Deploy to production

---

**Happy Event Streaming! 🚀**

For detailed information, see [SETUP.md](SETUP.md)
