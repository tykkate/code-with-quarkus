# Plan: Quarkus Kafka Debezium SQL Server CDC Application Setup

This Quarkus application has the necessary dependencies configured but lacks the actual CDC (Change Data Capture) implementation. The current code demonstrates basic messaging patterns with hardcoded data rather than capturing changes from SQL Server.

## Steps

1. **Create an instructions file** documenting the CDC application purpose, architecture, and setup requirements.
2. **Document current state** in the instructions, noting that dependencies are present but implementation is incomplete.
3. **Outline implementation requirements** for:
   - SQL Server connection configuration
   - Debezium connector setup for SQL Server CDC
   - Outbox pattern implementation
   - Change event handlers
   - Application properties configuration
4. **Provide setup instructions** for local development (SQL Server, Kafka broker requirements).
5. **Document expected workflow** for how CDC events flow through the system.

## Further Considerations

1. **Where to store the instructions?**
   - Option A: Create `SETUP.md` in the project root
   - Option B: Create `docs/CDC-SETUP.md` in a docs folder
   - Option C: Create `.instructions.md` at the root level

   **Recommendation**: Option A (`SETUP.md`) is most discoverable for developers.

2. **Should the instructions include code examples?**
   - Option A: Just architecture and configuration guidance
   - Option B: Include code snippets for key components
   - Option C: Full working implementation steps

   **Recommendation**: Option B - provide guidance with code examples for clarity.

3. **Scope of the instructions?**
   - Include detailed SQL Server setup instructions?
   - Include Docker compose setup for local development?

   **Recommendation**: Yes to both - makes the app truly runnable locally.

## Current Application State Analysis

### Dependencies & Extensions Currently Configured

**Kafka & Messaging:**
- `quarkus-kafka-client` - Core Kafka integration for Quarkus

**Debezium & CDC:**
- `camel-quarkus-debezium-sqlserver` - Camel integration with Debezium for SQL Server CDC
- `debezium-quarkus-outbox` - Outbox pattern implementation for Debezium

**Core Framework:**
- `quarkus-core` - Dependency injection framework
- `quarkus-junit5` - Testing framework

**BOM Imports:**
- `quarkus-bom` (v3.29.4) - Quarkus platform dependency management
- `camel-quarkus-bom` - Camel integration
- `debezium-bom` - Debezium integration

### Main Application Class (MyMessagingApplication.java)

**Current Implementation:**
- Simple reactive messaging demo with three message flows:
  1. **Producer**: Sends 5 hardcoded strings ("Hello", "with", "Quarkus", "Messaging", "message") to the "words-out" channel on startup
  2. **Processor**: Consumes from "words-in", converts to uppercase, sends to "uppercase" channel
  3. **Consumer**: Logs uppercase messages to stdout

- Uses Microprofile Reactive Messaging annotations (@Outgoing, @Incoming, @OnStartup, Emitter)
- No actual CDC or SQL Server integration logic yet

### Test Class (MyMessagingApplicationTest.java)

**Current Test Coverage:**
- Single test class with unit tests for the uppercase conversion method
- Tests verify the uppercase conversion works correctly
- Tests use direct messaging (no Kafka integration tested)
- Minimal coverage - only tests the message transformation logic

### Application Properties Configuration

**Current Configuration:**
```properties
mp.messaging.incoming.words-in.auto.offset.reset=earliest
mp.messaging.incoming.words-in.topic=words
mp.messaging.outgoing.words-out.topic=words
```

**What's Configured:**
- Kafka topics: "words" for both incoming and outgoing
- Auto offset reset to "earliest" for reading from the beginning

**What's Missing:**
- Kafka broker connection details (bootstrap servers)
- SQL Server database connection details
- Debezium connector configuration
- Outbox table configuration
- Change event handler configuration

### Kafka, Debezium, and SQL Server Readiness

**✅ Already Configured:**
- Dependencies for Debezium SQL Server CDC are present
- Debezium Outbox pattern dependency is included
- Camel Debezium SQL Server connector is available
- Quarkus Kafka messaging foundation is set up
- Correct Quarkus version (3.29.4) with platform BOM management

**❌ Still Needs Implementation:**
1. **Database Configuration**: No SQL Server connection properties
2. **Debezium Connector Configuration**: No connector properties for SQL Server CDC setup
3. **Outbox Implementation**: No outbox table model/entity classes
4. **Change Event Handlers**: No actual business logic to consume change events
5. **Kafka Producer/Consumer Implementation**: Current app uses simple demo messages, not real CDC data
6. **Application Properties**: Missing database URL, credentials, Kafka broker info, Debezium settings
7. **Error Handling & Monitoring**: No error handling for CDC failures
8. **Test Infrastructure**: No tests for actual CDC/Kafka flows

## Summary

The project has the **foundation laid** with all necessary dependencies, but the **actual CDC implementation is not yet done**. The current code demonstrates basic Quarkus messaging patterns with hardcoded demo data.
