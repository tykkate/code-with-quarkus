# Secure Debezium Configuration - Implementation Guide

## Problem Solved

**Before** ❌:
- Hardcoded passwords in JSON files committed to version control
- Credentials exposed in git history
- Different environments needed different passwords (dev/test/prod)
- No separation between configuration structure and secrets

**After** ✅:
- Credentials externalized from version control
- Configuration templates are version-controlled
- Credentials injected at deployment time from `.env`
- Settings stay in sync through single source of truth (`.env`)
- Production-safe deployment approach

## Architecture: Template + Deployment Pattern

```
┌─────────────────────────────────────────────────────────────┐
│ Git Repository (Version-Controlled)                         │
├─────────────────────────────────────────────────────────────┤
│ ✓ debezium-connector-config.template.json                   │
│ ✓ debezium-source-connector-config.template.json            │
│ ✓ deploy-connectors.sh (fills templates)                    │
│ ✓ setup-source-target.sh (calls deploy-connectors.sh)       │
│ ✓ .env (in .gitignore, NOT committed)                       │
└─────────────────────────────────────────────────────────────┘
                            ↓
                    [deploy-connectors.sh]
                            ↓
┌─────────────────────────────────────────────────────────────┐
│ Local Deployment (Runtime Generation)                       │
├─────────────────────────────────────────────────────────────┤
│ 1. Reads .env → Gets: DB_HOST, DB_PORT, DB_USER, DB_PASSWORD
│ 2. Reads template files → Get config structure               │
│ 3. Substitutes placeholders:                                │
│    __DB_HOST__ → "sqlserver-cdc"                            │
│    __DB_PORT__ → "1433"                                     │
│    __DB_USER__ → "sa"                                       │
│    __DB_PASSWORD__ → "YourStrong!Password123"               │
│ 4. Generates: debezium-connector-config.json (NOT committed)│
│ 5. Deploys via: curl POST → http://localhost:8083/connectors
│ 6. Kafka Connect receives fully populated config             │
└─────────────────────────────────────────────────────────────┘
```

## Files Involved

### 1. Template Files (✓ Version-Controlled)

**`debezium-connector-config.template.json`**
```json
{
  "config": {
    "database.hostname": "__DB_HOST__",        // ← Placeholder
    "database.port": "__DB_PORT__",            // ← Placeholder
    "database.user": "__DB_USER__",            // ← Placeholder
    "database.password": "__DB_PASSWORD__",    // ← Placeholder
    "database.dbname": "__DB_NAME__"           // ← Placeholder
    // ... rest of config
  }
}
```

**`debezium-source-connector-config.template.json`**
- Same structure with placeholders for source connector

### 2. Environment Variables (✗ NOT Version-Controlled)

**`.env`** (in .gitignore)
```bash
# Database Configuration
DB_HOST=sqlserver-cdc
DB_PORT=1433
DB_USER=sa
DB_PASSWORD=YourStrong!Password123     # ← Secret kept locally
DB_NAME=cdc_demo
```

### 3. Deployment Script (✓ Version-Controlled)

**`deploy-connectors.sh`**
- Reads `.env` file
- Validates all required variables are set
- Substitutes placeholders in templates
- Generates final JSON files (NOT committed)
- Deploys to Kafka Connect via REST API
- Fallback to manual deployment if Kafka Connect is down

### 4. Updated .gitignore (✓ Version-Controlled)

```gitignore
# Generated files with injected secrets (never commit)
debezium-connector-config.json
debezium-source-connector-config.json
```

## How Settings Stay in Sync

### Single Source of Truth: `.env` File

All configuration (both Java app and Debezium connectors) now reads from `.env`:

```
┌──────────────────────────────────┐
│ .env (Single Source of Truth)    │
│ - DB_HOST                        │
│ - DB_PORT                        │
│ - DB_USER                        │
│ - DB_PASSWORD                    │
│ - DB_NAME                        │
│ - TARGET_DB_HOST                 │
│ - TARGET_DB_PORT                 │
│ - TARGET_DB_USER                 │
│ - TARGET_DB_PASSWORD             │
│ - TARGET_DB_NAME                 │
└──────────────────────────────────┘
        ↙                ↘
   Java App          Debezium Connectors
   (via Quarkus      (via deploy-connectors.sh
    environment       substitution)
    variables)
```

### Synchronization Mechanism

When you need to change credentials:

1. **Edit `.env`** one time
   ```bash
   DB_PASSWORD=NewSecret!2024
   ```

2. **Java App** automatically picks up change (on restart):
   - Reads from environment variables
   - Configured in `application.properties`:
     ```properties
     quarkus.datasource.jdbc.url=jdbc:sqlserver://${DB_HOST}:${DB_PORT};database=${DB_NAME}
     quarkus.datasource.username=${DB_USER}
     quarkus.datasource.password=${DB_PASSWORD}
     ```

3. **Debezium Connectors** get updated:
   ```bash
   bash deploy-connectors.sh
   ```
   - Reads updated `.env`
   - Regenerates config files with new password
   - Deploys to Kafka Connect
   - Connectors restart with new credentials

**Result**: All components in sync, credentials changed in one place.

## Usage Workflow

### Initial Setup

```bash
# 1. Copy .env.example to .env and add real credentials
cp .env.example .env
# Edit .env with your actual database password

# 2. Run the full setup
bash setup-source-target.sh
# This internally calls: bash deploy-connectors.sh
```

### Updating Credentials

```bash
# 1. Update .env
nano .env  # Change DB_PASSWORD or other values

# 2. Redeploy Debezium connectors
bash deploy-connectors.sh

# 3. Restart Java app for it to pick up changes
# (or it will pick up on next startup)
```

### Manual Connector Deployment

If Kafka Connect is not running:
```bash
# Generate configs from templates and .env
bash deploy-connectors.sh

# Configs are now ready in:
# - debezium-connector-config.json
# - debezium-source-connector-config.json

# Deploy manually when Kafka Connect is ready:
curl -X POST http://localhost:8083/connectors \
  -H "Content-Type: application/json" \
  -d @debezium-connector-config.json

curl -X POST http://localhost:8083/connectors \
  -H "Content-Type: application/json" \
  -d @debezium-source-connector-config.json
```

### Environment-Specific Deployment

For different environments (dev/test/prod):

```bash
# Development
cp .env.dev .env
bash setup-source-target.sh

# Testing
cp .env.test .env
bash setup-source-target.sh

# Production
cp .env.prod .env
bash setup-source-target.sh
```

## Security Benefits

| Aspect | Before | After |
|--------|--------|-------|
| **Secrets in Repo** | ❌ Yes (hardcoded passwords) | ✅ No (only templates) |
| **Secrets in History** | ❌ Visible (permanent) | ✅ Only in .env (local only) |
| **Environment Isolation** | ❌ All same password | ✅ Each env has its own |
| **Credential Rotation** | ❌ Manual update 3+ files | ✅ Update .env once |
| **Access Control** | ❌ Everyone with repo access sees secrets | ✅ Secrets only on deployment machine |
| **Audit Trail** | ❌ No | ✅ Git only tracks template changes |

## Implementation Details

### Template Substitution Logic

`deploy-connectors.sh` uses `sed` for variable substitution:

```bash
sed \
    -e "s|__DB_HOST__|${DB_HOST}|g" \
    -e "s|__DB_PORT__|${DB_PORT}|g" \
    -e "s|__DB_USER__|${DB_USER}|g" \
    -e "s|__DB_PASSWORD__|${DB_PASSWORD}|g" \
    -e "s|__DB_NAME__|${DB_NAME}|g" \
    template.json > output.json
```

**Why `sed` with `|` delimiter?**
- Works with paths and special characters in passwords
- Standard Unix utility (available everywhere)
- No external dependencies

### REST API Deployment

```bash
curl -X POST http://localhost:8083/connectors \
    -H "Content-Type: application/json" \
    -d @config.json
```

**Benefits**:
- Kafka Connect REST API is the recommended way to deploy connectors
- Automatic validation of configuration
- Idempotent (redeploying updates config)
- Works in containerized environments

## Troubleshooting

### Issue: "Missing required environment variable: DB_PASSWORD"

**Cause**: `.env` file not found or variable not set

**Solution**:
```bash
cp .env.example .env
# Edit .env and fill in real values
echo "DB_PASSWORD=YourActualPassword" >> .env
```

### Issue: "Kafka Connect not available"

**Cause**: Kafka Connect container not running yet

**Solution**:
```bash
# deploy-connectors.sh will still generate the config files
# You can deploy manually when ready:
curl -X POST http://localhost:8083/connectors \
  -H "Content-Type: application/json" \
  -d @debezium-connector-config.json
```

### Issue: Connector fails with "Bad credentials"

**Cause**: `.env` has wrong database credentials

**Solution**:
```bash
# 1. Fix credentials in .env
nano .env

# 2. Redeploy
bash deploy-connectors.sh

# 3. Check connector status
curl http://localhost:8083/connectors/sqlserver-outbox-connector/status | jq
```

### Issue: Settings not syncing between Java app and Debezium

**Cause**: Updated `.env` but didn't restart components

**Solution**:
```bash
# 1. Update .env
nano .env

# 2. Redeploy Debezium connectors (they read .env via deploy-connectors.sh)
bash deploy-connectors.sh

# 3. Restart Java app (next startup will read updated .env)
# Stop and restart: ./mvnw quarkus:dev
```

## Best Practices

### ✅ DO

- ✅ **Keep .env in .gitignore** - Never commit secrets
- ✅ **Use deploy-connectors.sh** - Consistent deployment
- ✅ **Version-control .env.example** - Template for team
- ✅ **Rotate credentials regularly** - Update .env periodically
- ✅ **Use strong passwords** - Follow security guidelines
- ✅ **Store .env securely** - Vault, CI/CD secrets, etc.
- ✅ **Keep templates in git** - Enables reproducible deployments

### ❌ DON'T

- ❌ **Commit .env file** - Remove from history if accidentally committed
- ❌ **Commit generated JSON files** - They contain secrets
- ❌ **Share .env via email/chat** - Use secure secret management
- ❌ **Hardcode credentials** - Always use environment variables
- ❌ **Use same password everywhere** - Different envs, different secrets
- ❌ **Leave passwords in logs** - Use sanitization/masking

## Integration with CI/CD

### GitHub Actions Example

```yaml
deploy:
  runs-on: ubuntu-latest
  steps:
    - uses: actions/checkout@v2

    - name: Create .env from secrets
      run: |
        echo "DB_HOST=${{ secrets.DB_HOST }}" > .env
        echo "DB_PORT=${{ secrets.DB_PORT }}" >> .env
        echo "DB_USER=${{ secrets.DB_USER }}" >> .env
        echo "DB_PASSWORD=${{ secrets.DB_PASSWORD }}" >> .env
        echo "DB_NAME=${{ secrets.DB_NAME }}" >> .env

    - name: Deploy Debezium connectors
      run: bash deploy-connectors.sh
```

### GitLab CI Example

```yaml
deploy:
  stage: deploy
  script:
    - echo "DB_HOST=$DB_HOST" > .env
    - echo "DB_PORT=$DB_PORT" >> .env
    - echo "DB_USER=$DB_USER" >> .env
    - echo "DB_PASSWORD=$DB_PASSWORD" >> .env
    - echo "DB_NAME=$DB_NAME" >> .env
    - bash deploy-connectors.sh
```

## Files Summary

### What to Version-Control ✓
```
✓ debezium-connector-config.template.json
✓ debezium-source-connector-config.template.json
✓ deploy-connectors.sh
✓ setup-source-target.sh
✓ .gitignore (with generated configs excluded)
✓ .env.example
```

### What NOT to Version-Control ✗
```
✗ .env (contains actual passwords)
✗ debezium-connector-config.json (generated, contains passwords)
✗ debezium-source-connector-config.json (generated, contains passwords)
```

## Verification

To verify the secure setup is working:

```bash
# 1. Check .gitignore is blocking generated files
git status
# Should show nothing for debezium-connector-config.json

# 2. Verify .env exists and .env.example shows structure
ls -la .env.example .env
cat .env.example

# 3. Run deployment script
bash deploy-connectors.sh

# 4. Check generated configs have real credentials (not templates)
grep -E "__DB_|__TARGET_" debezium-connector-config.json
# Should return nothing - templates are filled

# 5. Verify credentials are NOT in git
git log --all -p -- debezium-connector-config.json | grep -i password
# Should return nothing - never committed

# 6. Check Kafka Connect has the connectors
curl http://localhost:8083/connectors | jq .
```

## Conclusion

This solution provides:
- ✅ **Security**: Credentials never in version control
- ✅ **Sync**: Single source of truth (.env)
- ✅ **Simplicity**: Simple shell script, no complex tooling
- ✅ **Flexibility**: Works with any environment (dev/test/prod)
- ✅ **Maintainability**: Template files show structure clearly
- ✅ **Auditability**: Git tracks configuration changes (templates), secrets kept separate

All components now follow the same pattern: **Configuration in templates, secrets in .env, deployment via scripts.**
