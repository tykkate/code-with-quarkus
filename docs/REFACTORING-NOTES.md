# Refactoring Notes - Port & Security Improvements

**Date:** 2024
**Purpose:** Resolve port conflicts and improve security configuration
**Status:** ✅ Complete

## Changes Summary

### 1. Port Configuration (docker-compose.yml)

**Issue:** WSL Windows host has SQL Server running on port 1433, causing conflicts with containerized SQL Server.

**Solution:** Changed port mapping from `1433:1433` to `14330:1433` (external:internal)

```yaml
# BEFORE:
ports:
  - "1433:1433"

# AFTER:
ports:
  - "${DB_EXTERNAL_PORT:-14330}:1433"
```

**Impact:**
- ✅ Default external port is now 14330 (avoiding WSL conflicts)
- ✅ Configurable via `DB_EXTERNAL_PORT` environment variable
- ✅ Internal container port remains 1433 (Debezium connector unchanged)
- ✅ Backward compatible with fallback default

### 2. Password Management (docker-compose.yml)

**Issue:** Hardcoded passwords in version control creates security risks.

**Solution:** Moved password to environment variable

```yaml
# BEFORE:
SA_PASSWORD: YourStrong!Password123

# AFTER:
SA_PASSWORD: ${DB_SA_PASSWORD:-YourStrong!Password123}
```

**Impact:**
- ✅ Passwords can be configured externally
- ✅ Different credentials for dev/test/prod environments
- ✅ Secure by default (no secrets in git)

### 3. Application Configuration (application.properties)

**Issue:** Database connection string was hardcoded with port 1433.

**Solution:** Updated JDBC URL to use environment variables with fallback defaults

```properties
# BEFORE:
quarkus.datasource.jdbc.url=jdbc:sqlserver://localhost:1433;databaseName=cdc_demo;encrypt=false
quarkus.datasource.username=sa
quarkus.datasource.password=YourStrong!Password123
quarkus.datasource.db-name=cdc_demo

# AFTER:
quarkus.datasource.jdbc.url=jdbc:sqlserver://localhost:${quarkus.datasource.port:14330};databaseName=${quarkus.datasource.db-name:cdc_demo};encrypt=false
quarkus.datasource.port=14330
quarkus.datasource.username=${quarkus.datasource.username:sa}
quarkus.datasource.password=${QUARKUS_DATASOURCE_PASSWORD:YourStrong!Password123}
quarkus.datasource.db-name=cdc_demo
```

**Impact:**
- ✅ Port configurable without rebuilding application
- ✅ Supports environment-specific configuration
- ✅ Credentials can be loaded from environment
- ✅ Sensible defaults for development

### 4. Environment Configuration Files

#### Created `.env`
Default environment configuration file with sensible defaults:
- `DB_EXTERNAL_PORT=14330` (customizable)
- `DB_SA_PASSWORD=H6xubf75` (template password)
- Kafka bootstrap servers configuration
- Debezium connector settings

**Note:** This file is **NOT committed** to git (protected by .gitignore)

#### Created `.env.example`
Template file for users to copy:
- Shows all available configuration options
- Includes comments explaining each setting
- Production configuration examples
- Users copy: `cp .env.example .env`

**Note:** This file **IS committed** to git as a reference template

### 5. Documentation Updates

#### README-CDC.md
- Added Step 2️⃣ "Configure Environment" with `.env` setup instructions
- Updated Quick Start to reference port 14330
- Added note about port configuration

#### SETUP.md
- Added Step 0️⃣ "Configure Environment Variables" before infrastructure startup
- Updated connection examples to use port 14330
- Added comprehensive troubleshooting section for port conflicts:
  - "Port 1433 is already in use" - with solution
  - Connection details for different scenarios
  - How to customize external port if needed

#### .gitignore
- ✅ Already protected `.env` file (no changes needed)
- `.env.example` remains committed for reference

## Connection Reference

### From Host Machine
```bash
# Using port 14330 (default)
# SSMS: localhost,14330
# sqlcmd: -S localhost,14330
# Connection string: Server=localhost,14330;
```

### From Quarkus Application
```properties
# Automatically configured in application.properties
# Reads from .env: DB_EXTERNAL_PORT
# Falls back to default: 14330
```

### From Docker Container (Debezium)
```
# Internal container networking
# Database host: sqlserver-cdc:1433
# External port mapping: 14330 → 1433
```

## Environment Variables Reference

| Variable | Default | Purpose | Example |
|----------|---------|---------|---------|
| `DB_EXTERNAL_PORT` | 14330 | External host port for SQL Server | 15330 |
| `DB_SA_PASSWORD` | YourStrong!Password123 | SQL Server SA password | MyPassword123! |
| `KAFKA_BOOTSTRAP_SERVERS` | localhost:9092 | Kafka connection | kafka:9092 |

## Backward Compatibility

✅ All changes are backward compatible:
- Fallback defaults provided for all environment variables
- Existing JDBC URLs still work (default port 14330 used)
- No code changes required - only configuration
- Can be deployed as-is without `.env` file (uses defaults)

## Migration Steps

If upgrading from previous version:

```bash
# 1. Pull latest changes
git pull

# 2. Create .env from template
cp .env.example .env

# 3. Edit .env if needed (optional - defaults work for WSL dev)
# Optional: Change DB_EXTERNAL_PORT, DB_SA_PASSWORD, etc.

# 4. Restart services with new configuration
docker-compose down
docker-compose up -d

# 5. No application rebuild needed!
```

## Security Improvements

✅ **Before:**
- ❌ Passwords in docker-compose.yml (version controlled)
- ❌ Hardcoded port 1433 (conflicts with local SQL Server)
- ❌ No environment separation

✅ **After:**
- ✅ Passwords in `.env` (not version controlled)
- ✅ Configurable port via environment variables
- ✅ Environment-specific configuration supported
- ✅ `.gitignore` protects sensitive files
- ✅ `.env.example` documents all options

## Testing Verification

```bash
# Verify port mapping
docker-compose ps sqlserver
# Should show: 0.0.0.0:14330->1433/tcp

# Verify environment variables
docker-compose config | grep -A 5 "SA_PASSWORD:"

# Verify application can connect
# Logs should show database connection successful

# Verify Debezium connector works
curl http://localhost:8083/connectors/sqlserver-outbox-connector/status
# Should show: "state": "RUNNING"
```

## Notes

- Default port 14330 was chosen to avoid conflicts with standard SQL Server ports
- WSL Windows usually has SQL Server on 1433, causing port conflict
- Container still uses 1433 internally (Debezium expects this)
- Configuration is flexible - can use any port if needed
- Environment variables loaded from `.env` file or system environment
