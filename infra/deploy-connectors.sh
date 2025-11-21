#!/bin/bash

# deploy-connectors.sh
# Deploys Debezium connectors by filling template files with environment variables
# This approach keeps credentials out of version control while allowing configuration to be managed

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Load environment variables from .env file
if [ -f "$SCRIPT_DIR/.env" ]; then
    set -a
    source "$SCRIPT_DIR/.env"
    set +a
    echo -e "${GREEN}✓ Loaded environment variables from .env${NC}"
else
    echo -e "${RED}✗ .env file not found${NC}"
    exit 1
fi

# Verify required environment variables
required_vars=(
    "DB_HOST"
    "DB_PORT"
    "DB_USER"
    "DB_PASSWORD"
    "DB_NAME"
)

echo -e "\n${YELLOW}Checking required environment variables...${NC}"
for var in "${required_vars[@]}"; do
    if [ -z "${!var}" ]; then
        echo -e "${RED}✗ Missing required environment variable: $var${NC}"
        exit 1
    fi
    echo -e "${GREEN}✓ $var is set${NC}"
done

# Function to substitute placeholders in template and deploy
deploy_connector() {
    local template_file=$1
    local output_file=$2
    local connector_name=$3

    echo -e "\n${YELLOW}Deploying ${connector_name}...${NC}"

    # Create output from template with environment variable substitution
    sed \
        -e "s|__DB_HOST__|${DB_HOST}|g" \
        -e "s|__DB_PORT__|${DB_PORT}|g" \
        -e "s|__DB_USER__|${DB_USER}|g" \
        -e "s|__DB_PASSWORD__|${DB_PASSWORD}|g" \
        -e "s|__DB_NAME__|${DB_NAME}|g" \
        "$template_file" > "$output_file"

    echo -e "${GREEN}✓ Generated $output_file${NC}"

    # Check if Kafka Connect is available
    if ! timeout 5 bash -c "echo >/dev/tcp/localhost/8083" 2>/dev/null; then
        echo -e "${YELLOW}⚠ Kafka Connect not available at localhost:8083${NC}"
        echo -e "${YELLOW}   Generated config file saved to: $output_file${NC}"
        echo -e "${YELLOW}   You can manually deploy it with:${NC}"
        echo -e "${YELLOW}   curl -X POST -H 'Content-Type: application/json' \\${NC}"
        echo -e "${YELLOW}     -d @$output_file \\${NC}"
        echo -e "${YELLOW}     http://localhost:8083/connectors${NC}"
        return 0
    fi

    # Deploy to Kafka Connect via REST API
    echo -e "${YELLOW}Sending connector config to Kafka Connect...${NC}"

    response=$(curl -s -X POST \
        -H "Content-Type: application/json" \
        -d @"$output_file" \
        http://localhost:8083/connectors 2>/dev/null)

    if echo "$response" | grep -q "name"; then
        echo -e "${GREEN}✓ ${connector_name} deployed successfully${NC}"
        echo "$response" | jq '.' 2>/dev/null || echo "$response"
    else
        echo -e "${RED}✗ Failed to deploy ${connector_name}${NC}"
        echo "$response"
        return 1
    fi
}

# Deploy both connectors
echo -e "\n${YELLOW}=== Deploying Debezium Connectors ===${NC}"

deploy_connector \
    "$SCRIPT_DIR/debezium-connector-config.template.json" \
    "$SCRIPT_DIR/debezium-connector-config.json" \
    "Outbox Connector"

deploy_connector \
    "$SCRIPT_DIR/debezium-source-connector-config.template.json" \
    "$SCRIPT_DIR/debezium-source-connector-config.json" \
    "Source CDC Connector"

echo -e "\n${GREEN}=== Deployment Complete ===${NC}"
echo -e "\n${YELLOW}To verify deployed connectors:${NC}"
echo -e "${YELLOW}  curl http://localhost:8083/connectors${NC}"
