# code-with-quarkus

A **Quarkus + Kafka + Debezium** application demonstrating Change Data Capture (CDC) with SQL Server and the Outbox Pattern for reliable event publishing.

This project implements a complete two-database CDC replication system with secure credential management and comprehensive documentation.

**Framework**: Quarkus 3.29.4 | **Language**: Java 21+ | **Build Tool**: Maven 3.8.1+

## 🚀 Quick Start

### One-Command Setup
```bash
bash infra/setup-source-target.sh
```

### Run the Application
```bash
./mvnw quarkus:dev
```

**Access points:**
- Application: http://localhost:8080
- Dev UI: http://localhost:8080/q/dev

## 📂 Project Structure

```
code-with-quarkus/
├── src/                                    # Application source code
│   ├── main/java/org/acme/                # Java application
│   │   ├── MyMessagingApplication.java    # Main app
│   │   ├── model/                         # Domain models
│   │   ├── handler/                       # Event handlers
│   │   └── service/                       # Business logic
│   ├── main/resources/
│   │   └── application.properties          # App configuration
│   └── test/                               # Tests
│
├── infra/                                  # Infrastructure files
│   ├── docker-compose.yml                 # Container orchestration
│   ├── database/                          # SQL initialization scripts
│   │   ├── init-cdc-database.sql
│   │   └── init-target-analytics-db.sql
│   ├── debezium-connector-config.template.json
│   ├── debezium-source-connector-config.template.json
│   ├── deploy-connectors.sh               # Deploy Debezium connectors
│   ├── setup-source-target.sh             # Full setup automation
│   └── quickstart.sh                      # Quick demo
│
├── docs/                                   # Documentation
│   ├── QUICK-REFERENCE.md                 # Get started quickly
│   ├── SECURE-DEBEZIUM-QUICK-REFERENCE.md # Security setup
│   ├── SECURE-DEBEZIUM-CONFIGURATION.md   # Complete guide
│   ├── CDC-SOURCE-TARGET-ARCHITECTURE.md  # Architecture details
│   ├── SOLUTION-SUMMARY.md                # Implementation summary
│   ├── BEFORE-AFTER-COMPARISON.md         # Before/after analysis
│   └── ... [12 additional guides]          # (see docs/ folder)
│
├── pom.xml                                 # Maven configuration
├── README.md                               # This file
└── .env.example                            # Environment template

```

## 📖 Documentation Hub

Start here based on your interest:

### 🎯 Getting Started
- **[Quick Reference](docs/QUICK-REFERENCE.md)** - Quick start guide with common commands
- **[Setup Instructions](docs/SETUP.md)** - Detailed setup walkthrough
- **[Quick Demo](infra/quickstart.sh)** - Automated demo script

### 🏗️ Architecture & Design
- **[CDC Architecture](docs/CDC-SOURCE-TARGET-ARCHITECTURE.md)** - Two-database replication design
- **[Implementation Summary](docs/SOLUTION-SUMMARY.md)** - How the solution works
- **[Option 3 Implementation](docs/OPTION-3-IMPLEMENTATION-SUMMARY.md)** - Full CDC implementation details

### 🔒 Security
- **[Secure Debezium - Quick Reference](docs/SECURE-DEBEZIUM-QUICK-REFERENCE.md)** - Secure credential management
- **[Secure Debezium - Complete Guide](docs/SECURE-DEBEZIUM-CONFIGURATION.md)** - Deep dive into security
- **[Security Fix Summary](docs/SECURITY-FIX-SUMMARY.md)** - Before/after security improvements
- **[Before-After Comparison](docs/BEFORE-AFTER-COMPARISON.md)** - Detailed comparison

### ✅ Implementation & Checklists
- **[Implementation Checklist](docs/IMPLEMENTATION-CHECKLIST.md)** - Verification steps
- **[Completion Report](docs/COMPLETION-REPORT.md)** - Project status

### 🔧 Infrastructure
- **[Docker Setup](infra/docker-compose.yml)** - Container configuration
- **[Deploy Connectors](infra/deploy-connectors.sh)** - Deploy Debezium safely
- **[Full Setup](infra/setup-source-target.sh)** - Automated infrastructure setup

## 🏃 Running the Application

### Development Mode
```bash
./mvnw quarkus:dev
```
- Enables live coding and hot reload
- Access Dev UI at http://localhost:8080/q/dev

### Production Build
```bash
./mvnw package
```
Run the packaged application:
```bash
java -jar target/quarkus-app/quarkus-run.jar
```

### Native Executable
Build a native image:
```bash
./mvnw package -Dnative
```

## 🐳 Infrastructure Setup

### Quick Setup (Docker + Kafka + SQL Server)
```bash
bash infra/setup-source-target.sh
```

This command:
1. ✅ Starts Docker containers (SQL Server, Kafka, Kafka Connect, Zookeeper)
2. ✅ Initializes source database (cdc_demo)
3. ✅ Initializes target database (analytics_db)
4. ✅ Deploys Debezium connectors
5. ✅ Verifies connector status

### Manual Connector Deployment
```bash
cd infra
bash deploy-connectors.sh
```

### Update Credentials
```bash
nano .env                 # Edit database password
bash infra/deploy-connectors.sh  # Redeploy connectors
```

## 🔐 Credential Management

### Setup
```bash
cp .env.example .env
nano .env  # Add real database password
```

### Key Features
- ✅ Credentials never in git repository
- ✅ Template-based configuration (safe to version-control)
- ✅ Single `.env` file syncs all components (Java app + Debezium)
- ✅ Automated deployment via `deploy-connectors.sh`

**For detailed security information, see [Secure Debezium Quick Reference](docs/SECURE-DEBEZIUM-QUICK-REFERENCE.md)**

## 🏗️ Architecture Overview

### Option 3: Two-Database CDC Replication
```
┌─────────────────┐         ┌──────────────┐
│  SQL Server     │         │   Debezium   │
│   cdc_demo      │◄────────│  Connectors  │
│   (Source)      │  CDC    │              │
└─────────────────┘         └──────────────┘
         ▲                          │
         │                          │ Outbox Pattern
         │                    ┌─────▼──────┐
    Inserts/Updates      ┌───┤   Kafka    ├────┐
    Deletes              │   └────────────┘    │
         │               │                     │
         ▼               ▼                     ▼
    ┌─────────────┐  ┌──────────────┐   ┌──────────────┐
    │  Quarkus    │  │  Debezium    │   │ Analytics DB │
    │ Application │  │  Outbox      │   │  (Target)    │
    │             │  │  Connector   │   │              │
    └─────────────┘  └──────────────┘   └──────────────┘
         │                    │               ▲
         └────────────────────┴───────────────┘
              Event-Driven Architecture
```

**Key Components:**
- **Source DB (cdc_demo)**: Where data originates
- **Quarkus App**: Creates sample data and events
- **Debezium**: Captures changes via CDC
- **Kafka**: Reliable event streaming
- **Analytics DB**: Real-time data replication target

## 📊 Technology Stack

| Component | Version | Purpose |
|-----------|---------|---------|
| Quarkus | 3.29.4 | Microframework |
| Java | 21+ | Runtime |
| Maven | 3.8.1+ | Build tool |
| Apache Kafka | Latest | Event streaming |
| Debezium | CDC connector |
| SQL Server | 2022 | Source & target databases |
| Docker | Compose | Infrastructure orchestration |

## 🔍 Key Features

✅ **Change Data Capture (CDC)** - Real-time data replication
✅ **Outbox Pattern** - Reliable event publishing
✅ **Dual Debezium Connectors** - Outbox + Source table replication
✅ **Secure Credentials** - Template-based config, .env secrets
✅ **Event-Driven** - Kafka-based asynchronous processing
✅ **Two-Database Replication** - Source to analytics database
✅ **Comprehensive Documentation** - 12+ detailed guides
✅ **Automated Setup** - One-command infrastructure initialization

## 📚 Common Tasks

### View Kafka Topics
```bash
docker-compose exec kafka kafka-topics.sh \
  --bootstrap-server localhost:9092 \
  --list
```

### Monitor Debezium Connectors
```bash
curl http://localhost:8083/connectors | jq .
```

### Check Application Logs
```bash
./mvnw quarkus:dev  # Already shows logs
```

### Query Source Database
```bash
docker-compose exec sqlserver-cdc sqlcmd \
  -S localhost \
  -U sa \
  -P YourPassword \
  -d cdc_demo \
  -Q "SELECT * FROM customers"
```

## 🐛 Troubleshooting

### Connectors not deploying
See [Secure Debezium Configuration](docs/SECURE-DEBEZIUM-CONFIGURATION.md#troubleshooting)

### Database connection issues
1. Verify `.env` has correct credentials
2. Check containers are running: `docker ps`
3. Run setup again: `bash infra/setup-source-target.sh`

### Port conflicts
If ports are in use, update `docker-compose.yml` in `infra/` folder

## 🔗 External Resources

- **Quarkus**: https://quarkus.io/
- **Kafka**: https://kafka.apache.org/
- **Debezium**: https://debezium.io/
- **SQL Server**: https://www.microsoft.com/sql-server/

## 📝 License

This project follows the same license as Quarkus

## 🤝 Contributing

See documentation in `docs/` folder for implementation details and architecture

---

**Last Updated**: November 2025
**Documentation**: [See all docs](docs/)
**Infrastructure**: [See infra setup](infra/)
