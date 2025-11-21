-- ========================================================
-- SQL Server Target Analytics Database Initialization Script
-- ========================================================
-- This script sets up the target analytics database
-- where CDC events will be replicated from cdc_demo
--
-- Database: analytics_db (separate from cdc_demo)
-- Purpose: Store replicated business tables for analytics, reporting, and failover
--
-- Usage:
-- 1. Connect to SQL Server with sa account
-- 2. Run this script against the master database
-- ========================================================

-- Create the target analytics database
IF NOT EXISTS (SELECT * FROM sys.databases WHERE name = 'analytics_db')
BEGIN
    CREATE DATABASE analytics_db;
    PRINT N'✓ Created analytics_db database';
END
ELSE
BEGIN
    PRINT N'✓ analytics_db database already exists';
END
GO

USE analytics_db;
GO

-- ========================================================
-- Customers Table (Replicated from cdc_demo.customers)
-- ========================================================
-- Stores replicated customer data from source database
-- Synced via Debezium CDC and Kafka
--
-- Column descriptions:
-- - id: Customer unique identifier (primary key)
-- - email: Customer email address
-- - name: Customer full name
-- - status: Customer status (ACTIVE, INACTIVE, SUSPENDED)
-- - created_at: Record creation timestamp
-- - updated_at: Last update timestamp
-- - last_synced_at: Last CDC sync timestamp
-- ========================================================

IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'customers' AND TABLE_SCHEMA = 'dbo')
BEGIN
    CREATE TABLE dbo.customers (
        id NVARCHAR(255) NOT NULL PRIMARY KEY,
        email NVARCHAR(255) NOT NULL,
        name NVARCHAR(255) NOT NULL,
        status NVARCHAR(50) DEFAULT 'ACTIVE',
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        updated_at DATETIME2 DEFAULT GETUTCDATE(),
        last_synced_at DATETIME2 DEFAULT GETUTCDATE(),
        CONSTRAINT uq_customers_email UNIQUE(email)
    );

    PRINT N'✓ Created customers table';
END
ELSE
BEGIN
    PRINT N'✓ customers table already exists';
END
GO

-- ========================================================
-- Orders Table (Replicated from cdc_demo.orders)
-- ========================================================
-- Stores replicated order data from source database
-- Synced via Debezium CDC and Kafka
--
-- Column descriptions:
-- - id: Order unique identifier (primary key)
-- - customer_id: Foreign key to customers table
-- - amount: Order amount in currency units
-- - status: Order status (PENDING, SHIPPED, DELIVERED, CANCELLED)
-- - created_at: Record creation timestamp
-- - updated_at: Last update timestamp
-- - last_synced_at: Last CDC sync timestamp
-- ========================================================

IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'orders' AND TABLE_SCHEMA = 'dbo')
BEGIN
    CREATE TABLE dbo.orders (
        id NVARCHAR(255) NOT NULL PRIMARY KEY,
        customer_id NVARCHAR(255) NOT NULL,
        amount DECIMAL(18, 2) NOT NULL,
        status NVARCHAR(50) DEFAULT 'PENDING',
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        updated_at DATETIME2 DEFAULT GETUTCDATE(),
        last_synced_at DATETIME2 DEFAULT GETUTCDATE(),
        CONSTRAINT fk_orders_customer FOREIGN KEY (customer_id) REFERENCES dbo.customers(id)
    );

    PRINT N'✓ Created orders table';
END
ELSE
BEGIN
    PRINT N'✓ orders table already exists';
END
GO

-- ========================================================
-- CDC Sync Log Table
-- ========================================================
-- Tracks CDC sync operations for monitoring and debugging
--
-- Column descriptions:
-- - sync_id: Unique sync operation identifier
-- - table_name: Source table being synced
-- - operation: CDC operation (INSERT, UPDATE, DELETE)
-- - record_count: Number of records processed
-- - sync_timestamp: When the sync occurred
-- - status: Sync status (SUCCESS, ERROR, PENDING)
-- - error_message: Error details if status is ERROR
-- ========================================================

IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'cdc_sync_log' AND TABLE_SCHEMA = 'dbo')
BEGIN
    CREATE TABLE dbo.cdc_sync_log (
        sync_id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
        table_name NVARCHAR(255) NOT NULL,
        operation NVARCHAR(50) NOT NULL,
        record_count INT DEFAULT 0,
        sync_timestamp DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        status NVARCHAR(50) NOT NULL DEFAULT 'PENDING',
        error_message NVARCHAR(MAX) NULL,
        processed_at DATETIME2 NULL
    );

    PRINT N'✓ Created cdc_sync_log table';
END
ELSE
BEGIN
    PRINT N'✓ cdc_sync_log table already exists';
END
GO

-- ========================================================
-- Indexes for Performance
-- ========================================================

-- Customers indexes
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_customers_email' AND object_id = OBJECT_ID('dbo.customers'))
BEGIN
    CREATE INDEX idx_customers_email ON dbo.customers(email);
    PRINT N'✓ Created index on customers.email';
END
ELSE
    PRINT N'✓ Index on customers.email already exists';
GO

IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_customers_status' AND object_id = OBJECT_ID('dbo.customers'))
BEGIN
    CREATE INDEX idx_customers_status ON dbo.customers(status);
    PRINT N'✓ Created index on customers.status';
END
ELSE
    PRINT N'✓ Index on customers.status already exists';
GO

-- Orders indexes
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_orders_customer_id' AND object_id = OBJECT_ID('dbo.orders'))
BEGIN
    CREATE INDEX idx_orders_customer_id ON dbo.orders(customer_id);
    PRINT N'✓ Created index on orders.customer_id';
END
ELSE
    PRINT N'✓ Index on orders.customer_id already exists';
GO

IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_orders_status' AND object_id = OBJECT_ID('dbo.orders'))
BEGIN
    CREATE INDEX idx_orders_status ON dbo.orders(status);
    PRINT N'✓ Created index on orders.status';
END
ELSE
    PRINT N'✓ Index on orders.status already exists';
GO

IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_orders_created_at' AND object_id = OBJECT_ID('dbo.orders'))
BEGIN
    CREATE INDEX idx_orders_created_at ON dbo.orders(created_at);
    PRINT N'✓ Created index on orders.created_at';
END
ELSE
    PRINT N'✓ Index on orders.created_at already exists';
GO

-- CDC Sync Log indexes
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_sync_log_table' AND object_id = OBJECT_ID('dbo.cdc_sync_log'))
BEGIN
    CREATE INDEX idx_sync_log_table ON dbo.cdc_sync_log(table_name, sync_timestamp DESC);
    PRINT N'✓ Created index on cdc_sync_log.table_name';
END
ELSE
    PRINT N'✓ Index on cdc_sync_log already exists';
GO

-- ========================================================
-- Summary
-- ========================================================
PRINT N'';
PRINT N'========================================================';
PRINT N'Analytics Database Initialization Complete';
PRINT N'========================================================';
PRINT N'Database: analytics_db';
PRINT N'Tables created: customers, orders, cdc_sync_log';
PRINT N'Purpose: Target database for CDC replication';
PRINT N'';
PRINT N'Next steps:';
PRINT N'1. Configure Debezium to capture source tables';
PRINT N'2. Set up Kafka topics for customers and orders';
PRINT N'3. Deploy TargetEventHandler to persist events';
PRINT N'========================================================';
