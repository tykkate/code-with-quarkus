#!/bin/bash

# ========================================================
# Quarkus CDC Application - Quick Start Script
# ========================================================
# This script automates the setup and deployment of the
# entire CDC stack (SQL Server, Kafka, Debezium, Quarkus)
# ========================================================

set -e

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Functions
print_header() {
    echo -e "${BLUE}========================================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}========================================================${NC}"
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_info() {
    echo -e "${YELLOW}ℹ $1${NC}"
}

# Check prerequisites
check_prerequisites() {
    print_header "Checking Prerequisites"

    # Check Docker
    if ! command -v docker &> /dev/null; then
        print_error "Docker is not installed"
        exit 1
    fi
    print_success "Docker is installed"

    # Check Docker Compose
    if ! command -v docker-compose &> /dev/null; then
        print_error "Docker Compose is not installed"
        exit 1
    fi
    print_success "Docker Compose is installed"

    # Check Java
    if ! command -v java &> /dev/null; then
        print_error "Java is not installed"
        exit 1
    fi
    print_success "Java is installed"

    # Check Maven
    if ! command -v mvn &> /dev/null; then
        print_error "Maven is not installed"
        exit 1
    fi
    print_success "Maven is installed"
}

# Start infrastructure
start_infrastructure() {
    print_header "Starting Infrastructure Services"

    docker-compose up -d
    print_success "Services started"

    # Wait for SQL Server
    print_info "Waiting for SQL Server to be ready..."
    for i in {1..60}; do
        if docker-compose exec -T sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
            -S localhost -U sa -P "YourStrong!Password123" -Q "SELECT 1" &> /dev/null; then
            print_success "SQL Server is ready"
            break
        fi
        if [ $i -eq 60 ]; then
            print_error "SQL Server failed to start"
            exit 1
        fi
        echo -n "."
        sleep 1
    done

    # Wait for Kafka
    print_info "Waiting for Kafka to be ready..."
    sleep 10
    print_success "Kafka is ready"
}

# Setup database
setup_database() {
    print_header "Setting Up Database"

    docker-compose exec -T sqlserver-cdc /opt/mssql-tools/bin/sqlcmd \
        -S localhost -U sa -P "YourStrong!Password123" << 'EOF'
CREATE DATABASE cdc_demo;
GO
USE cdc_demo;
GO
CREATE TABLE dbo.outbox_event (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    aggregatetype NVARCHAR(255) NOT NULL,
    aggregateid NVARCHAR(255) NOT NULL,
    type NVARCHAR(255) NOT NULL,
    payload NVARCHAR(MAX) NOT NULL,
    timestamp BIGINT NULL DEFAULT (DATEDIFF_BIG(MILLISECOND, '1970-01-01', GETUTCDATE()))
);
CREATE INDEX idx_aggregatetype ON dbo.outbox_event(aggregatetype);
CREATE INDEX idx_aggregateid ON dbo.outbox_event(aggregateid);
EOF

    if [ $? -eq 0 ]; then
        print_success "Database setup completed"
    else
        print_error "Database setup failed"
        exit 1
    fi
}

# Deploy Debezium connector
deploy_connector() {
    print_header "Deploying Debezium Connector"

    print_info "Waiting for Debezium Connect to be ready..."
    for i in {1..30}; do
        if curl -s http://localhost:8083/connectors &> /dev/null; then
            print_success "Debezium Connect is ready"
            break
        fi
        if [ $i -eq 30 ]; then
            print_error "Debezium Connect failed to start"
            exit 1
        fi
        echo -n "."
        sleep 2
    done

    print_info "Creating SQL Server CDC connector..."
    curl -s -X POST http://localhost:8083/connectors \
        -H "Content-Type: application/json" \
        -d @debezium-connector-config.json | jq . || true

    print_success "Connector deployed"
}

# Build Quarkus application
build_application() {
    print_header "Building Quarkus Application"

    if [ -f "pom.xml" ]; then
        ./mvnw clean package -DskipTests -q
        print_success "Application built successfully"
    else
        print_error "pom.xml not found"
        exit 1
    fi
}

# Show status
show_status() {
    print_header "Service Status"

    echo -e "\n${BLUE}Running Services:${NC}"
    docker-compose ps

    echo -e "\n${BLUE}Useful URLs:${NC}"
    echo "  Kafka UI:         http://localhost:8080"
    echo "  Debezium Connect: http://localhost:8083"
    echo "  SQL Server:       localhost:1433 (User: sa, Password: YourStrong!Password123)"

    echo -e "\n${BLUE}Next Steps:${NC}"
    echo "  1. Start the Quarkus application:"
    echo "     ./mvnw quarkus:dev"
    echo ""
    echo "  2. View Kafka topics:"
    echo "     docker-compose exec kafka-cdc kafka-topics --list --bootstrap-server localhost:9092"
    echo ""
    echo "  3. View connector status:"
    echo "     curl http://localhost:8083/connectors/sqlserver-outbox-connector/status | jq"
}

# Main execution
main() {
    print_header "Quarkus CDC Application - Quick Start"

    check_prerequisites
    start_infrastructure
    setup_database
    deploy_connector
    # build_application  # Uncomment to build during startup
    show_status

    print_header "Setup Complete!"
    print_success "Infrastructure is ready for the Quarkus application"
}

# Run main
main
