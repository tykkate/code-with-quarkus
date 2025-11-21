#!/bin/bash
# Quick Setup Script for Option 3: Source-to-Target CDC Replication
# This script automates the setup of two-database CDC replication

set -e

echo "=========================================="
echo "CDC Source-to-Target Replication Setup"
echo "=========================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Step 1: Start infrastructure
echo -e "${BLUE}[1/5]${NC} Starting Docker infrastructure..."
docker-compose up -d
sleep 10
echo -e "${GREEN}✓${NC} Infrastructure started"
echo ""

# Step 2: Wait for SQL Server to be ready
echo -e "${BLUE}[2/5]${NC} Waiting for SQL Server to be ready..."
for i in {1..30}; do
    if docker-compose exec -T sqlserver-cdc /opt/mssql-tools/bin/sqlcmd -S localhost -U sa -P "YourStrong!Password123" -Q "SELECT 1" >/dev/null 2>&1; then
        echo -e "${GREEN}✓${NC} SQL Server is ready"
        break
    fi
    echo "  Attempt $i/30..."
    sleep 2
done
echo ""

# Step 3: Initialize source database (cdc_demo)
echo -e "${BLUE}[3/5]${NC} Initializing source database (cdc_demo)..."
docker-compose exec -T sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
    -S localhost \
    -U sa \
    -P "YourStrong!Password123" \
    -i /var/opt/mssql/init-cdc-database.sql > /dev/null
echo -e "${GREEN}✓${NC} Source database initialized"
echo ""

# Step 4: Initialize target database (analytics_db)
echo -e "${BLUE}[4/5]${NC} Initializing target database (analytics_db)..."
docker-compose exec -T sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
    -S localhost \
    -U sa \
    -P "YourStrong!Password123" \
    -i /var/opt/mssql/init-target-analytics-db.sql > /dev/null
echo -e "${GREEN}✓${NC} Target database initialized"
echo ""

# Step 5: Deploy Debezium connectors
echo -e "${BLUE}[5/5]${NC} Deploying Debezium connectors..."
sleep 10  # Wait for Kafka Connect to be ready

# Use the secure deployment script that fills templates from .env
bash deploy-connectors.sh

sleep 5

# Verify connectors
echo ""
echo "=========================================="
echo "Setup Complete!"
echo "=========================================="
echo ""
echo -e "${BLUE}Connectors Status:${NC}"
CONNECTORS=$(curl -s http://localhost:8083/connectors | jq -r '.[]')
for connector in $CONNECTORS; do
    STATUS=$(curl -s http://localhost:8083/connectors/$connector/status | jq -r '.connector.state')
    echo "  $connector: $STATUS"
done

echo ""
echo -e "${BLUE}Database Status:${NC}"
SOURCE_TABLES=$(docker-compose exec -T sqlserver-cdc /opt/mssql-tools/bin/sqlcmd -S localhost -U sa -P "YourStrong!Password123" -d cdc_demo -Q "SELECT COUNT(*) FROM customers" -h -1 | tr -d ' ')
TARGET_TABLES=$(docker-compose exec -T sqlserver-cdc /opt/mssql-tools/bin/sqlcmd -S localhost -U sa -P "YourStrong!Password123" -d analytics_db -Q "SELECT COUNT(*) FROM customers" -h -1 | tr -d ' ')
echo "  Source (cdc_demo.customers): $SOURCE_TABLES records"
echo "  Target (analytics_db.customers): $TARGET_TABLES records"

echo ""
echo -e "${YELLOW}Next Steps:${NC}"
echo "  1. Build the application:"
echo "     ./mvnw clean package -DskipTests"
echo ""
echo "  2. Run the application:"
echo "     ./mvnw quarkus:dev"
echo ""
echo "  3. The app will:"
echo "     - Create sample customers and orders in cdc_demo"
echo "     - Publish events to Kafka"
echo "     - Debezium connectors will capture changes"
echo "     - TargetEventHandler will replicate to analytics_db"
echo ""
echo "  4. Monitor replication:"
echo "     - Check application logs for TargetEventHandler messages"
echo "     - Query analytics_db.customers and orders tables"
echo "     - Review analytics_db.cdc_sync_log for CDC operations"
echo ""
echo "=========================================="
