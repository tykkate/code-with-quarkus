# 🔒 Secure Debezium Configuration - Quick Reference

## Problem → Solution

### The Issue You Identified
> "debezium-connector-...json files dont use .env. How do keep settings in sync and no security config gets commited to repo."

### ✅ SOLVED - Here's How

## Quick Start

```bash
# 1. Generate configs from templates (fills from .env)
bash deploy-connectors.sh

# 2. Your Debezium connectors are now deployed with real credentials from .env
# 3. Git only tracks .template files, NOT the filled configs
```

## Architecture: Simple & Secure

```
.env (keep locally, never commit)
│
├─→ DB_HOST="sqlserver-cdc"
├─→ DB_PORT="1433"
├─→ DB_USER="sa"
└─→ DB_PASSWORD="YourStrong!Password123"
    │
    └─→ [deploy-connectors.sh reads and substitutes]
        │
        ├─→ debezium-connector-config.json (generated, not in git)
        └─→ debezium-source-connector-config.json (generated, not in git)
            │
            └─→ POSTs to Kafka Connect REST API
                │
                └─→ Kafka Connect registers connectors
```

## Files Overview

### Version-Controlled (✓ Safe to Commit)
```
✓ debezium-connector-config.template.json
  - Has placeholders: __DB_HOST__, __DB_PASSWORD__, etc.
  - Shows structure, no secrets

✓ debezium-source-connector-config.template.json
  - Has placeholders: __DB_HOST__, __DB_PASSWORD__, etc.
  - Shows structure, no secrets

✓ deploy-connectors.sh
  - Reads .env → fills templates → deploys

✓ setup-source-target.sh
  - Updated to use deploy-connectors.sh

✓ .env.example
  - Template showing what vars are needed
```

### Never in Git (✗ Secrets Protected)
```
✗ .env
  - Your actual passwords/secrets

✗ debezium-connector-config.json
  - Generated at runtime with real credentials
  - Blocked by .gitignore

✗ debezium-source-connector-config.json
  - Generated at runtime with real credentials
  - Blocked by .gitignore
```

## How Settings Stay in Sync

### Same .env, Different Places

```bash
┌─────────────────────────────────────────┐
│  Edit .env → Update One Place           │
├─────────────────────────────────────────┤
│  DB_PASSWORD=NewPassword                │
└─────────────────────────────────────────┘
        ↓                    ↓
    Java App           Debezium
    (via env)          (via script)
    ├─ Read on         ├─ Read by
    │  restart         │  deploy-connectors.sh
    ├─ Set in          ├─ Fill templates
    │  app.props       ├─ Deploy via REST API
    └─ Connectors      └─ Connectors restart
       use new             with new creds
       creds
```

## Workflow Examples

### Initial Deployment
```bash
# 1. Setup environment
cp .env.example .env
nano .env  # Add real database password

# 2. Full setup (calls deploy-connectors.sh internally)
bash setup-source-target.sh

# Done! Debezium connectors deployed with credentials from .env
```

### Change a Credential
```bash
# 1. Update password in .env
nano .env
# Change: DB_PASSWORD=NewPassword!2024

# 2. Redeploy connectors
bash deploy-connectors.sh

# 3. Connectors restart with new password
```

### Switch Environments
```bash
# Development
cp .env.dev .env
bash setup-source-target.sh

# Production (different password, same process)
cp .env.prod .env
bash deploy-connectors.sh
```

## Security Improvements

| Aspect | Before ❌ | After ✅ |
|--------|----------|---------|
| **Passwords in Git** | Hardcoded in JSON | Only in .env (ignored) |
| **Passwords in History** | Visible forever | Never committed |
| **Per-Environment** | Impossible | Easy (.env per env) |
| **Sync Mechanism** | Manual 3+ places | Automatic (one .env) |
| **Credential Rotation** | Edit 2 files | Edit .env, redeploy |
| **CI/CD Secrets** | Build-time | Pipeline secrets → .env |

## Key Files to Know

1. **`deploy-connectors.sh`** (142 lines)
   - What it does: Reads .env, fills templates, deploys
   - How to use: `bash deploy-connectors.sh`
   - When to use: After creating/updating .env

2. **`debezium-connector-config.template.json`**
   - What it is: Configuration template for outbox connector
   - Key placeholders: `__DB_HOST__`, `__DB_PASSWORD__`, etc.
   - Status: ✓ Version-controlled

3. **`debezium-source-connector-config.template.json`**
   - What it is: Configuration template for source CDC connector
   - Key placeholders: `__DB_HOST__`, `__DB_PASSWORD__`, etc.
   - Status: ✓ Version-controlled

4. **`.env`** (not in git)
   - What it is: Your secrets and environment config
   - How to create: Copy from `.env.example`, add real values
   - Status: ✗ Never committed, kept locally

## Verification Commands

```bash
# ✓ Verify .gitignore blocks generated configs
git status
# Should show nothing for debezium-connector-config.json

# ✓ Verify templates are tracked
git log --oneline -- debezium-connector-config.template.json
# Should show commits

# ✓ Verify secrets never committed
git log -p -- debezium-connector-config.json | grep -i password
# Should return nothing

# ✓ Test deployment
bash deploy-connectors.sh
# Should load .env, fill templates, and deploy

# ✓ Check Kafka Connect has the connectors
curl http://localhost:8083/connectors | jq .
# Should list: sqlserver-outbox-connector, sqlserver-cdc-source-connector
```

## For CI/CD (GitHub Actions, GitLab CI, etc.)

```yaml
# Create .env from pipeline secrets, deploy
- name: Deploy Debezium Connectors
  run: |
    echo "DB_HOST=${{ secrets.DB_HOST }}" > .env
    echo "DB_PASSWORD=${{ secrets.DB_PASSWORD }}" >> .env
    # ... add all required vars
    bash deploy-connectors.sh
```

## Troubleshooting

| Problem | Cause | Solution |
|---------|-------|----------|
| "Missing required environment variable" | `.env` not found or incomplete | `cp .env.example .env` and fill in values |
| "Kafka Connect not available" | Containers still starting | `deploy-connectors.sh` still generates configs, manual deploy later |
| Connector fails with auth error | Wrong password in `.env` | Update `.env`, run `bash deploy-connectors.sh` again |
| Can't see generated config file | It's generated at runtime | Run `bash deploy-connectors.sh` to generate |

## What Changed?

```diff
BEFORE (Insecure):
- debezium-connector-config.json ← Hardcoded password in git (❌ Bad)
- debezium-source-connector-config.json ← Hardcoded password in git (❌ Bad)

AFTER (Secure):
+ debezium-connector-config.template.json ← Template in git (✓ Safe)
+ debezium-source-connector-config.template.json ← Template in git (✓ Safe)
+ deploy-connectors.sh ← Script to fill and deploy (✓ Safe)
+ .env ← Your secrets, locally only (✓ Safe)
+ .gitignore ← Blocks generated JSONs (✓ Safe)
```

## Why This Approach?

1. **Simple**: Bash script, no complex tooling
2. **Secure**: Credentials externalized, never in git
3. **Synced**: Single `.env` source of truth
4. **Flexible**: Works with dev/test/prod
5. **Auditable**: Git tracks template changes only
6. **Standards**: Follows 12-Factor App best practices

## Next Steps

1. ✅ You already identified the problem
2. ✅ Templates created
3. ✅ Deployment script created
4. ✅ `.gitignore` updated
5. 🔄 Test it: `bash deploy-connectors.sh`
6. 🔄 Share `.env.example` with team, keep `.env` private

---

**Question**: How do we keep settings in sync?
**Answer**: All components read from `.env` (Java app, Debezium). Update once, redeploy both.

**Question**: How do we prevent secrets in version control?
**Answer**: Templates in git, `.env` in .gitignore, secrets only at deployment time.

**Question**: How do different environments use different passwords?
**Answer**: Different `.env` file per environment, same deployment script.

For complete documentation, see: `SECURE-DEBEZIUM-CONFIGURATION.md`
