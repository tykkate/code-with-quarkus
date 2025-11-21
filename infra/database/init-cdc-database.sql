-- ========================================================
-- SQL Server CDC Database Initialization Script
-- ========================================================
-- This script sets up the SQL Server database with the
-- outbox table required for Debezium CDC integration
--
-- Usage:
-- 1. Connect to SQL Server with sa account
-- 2. Run this script against the master database
-- ========================================================

-- Drop database if exists (for development/testing only)
-- IF EXISTS (SELECT * FROM sys.databases WHERE name = 'cdc_demo')
-- BEGIN
--     DROP DATABASE cdc_demo;
-- END
-- GO

-- Create the CDC demo database
IF NOT EXISTS (SELECT * FROM sys.databases WHERE name = 'cdc_demo')
BEGIN
    CREATE DATABASE cdc_demo;
END
GO

USE cdc_demo;
GO

-- ========================================================
-- Outbox Event Table
-- ========================================================
-- This table follows Debezium's standard outbox pattern
--
-- Column descriptions:
-- - id: Unique event ID (UUID) - becomes Kafka message header
-- - aggregatetype: Domain event type - determines Kafka topic
-- - aggregateid: Business entity ID - becomes Kafka message key
-- - type: Event type descriptor (CREATED, UPDATED, DELETED, etc.)
-- - payload: Event data in JSON format
-- - timestamp: Event creation timestamp in milliseconds
-- ========================================================

IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'outbox_event' AND TABLE_SCHEMA = 'dbo')
BEGIN
    CREATE TABLE dbo.outbox_event (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
        aggregatetype NVARCHAR(255) NOT NULL,
        aggregateid NVARCHAR(255) NOT NULL,
        type NVARCHAR(255) NOT NULL,
        payload NVARCHAR(MAX) NOT NULL,
        timestamp BIGINT NULL DEFAULT (DATEDIFF_BIG(MILLISECOND, '1970-01-01', GETUTCDATE())),
        created_at DATETIME2 DEFAULT GETUTCDATE()
    );

    PRINT N'✓ Created outbox_event table';
END
ELSE
BEGIN
    PRINT N'✓ outbox_event table already exists';
END
GO

-- ========================================================
-- Indexes for Performance
-- ========================================================

-- Index on aggregatetype for topic routing lookups
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_aggregatetype' AND object_id = OBJECT_ID('dbo.outbox_event'))
BEGIN
    CREATE INDEX idx_aggregatetype ON dbo.outbox_event(aggregatetype);
    PRINT N'✓ Created index on aggregatetype';
END
ELSE
    PRINT N'✓ Index on aggregatetype already exists';
GO

-- Index on aggregateid for message key lookups
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_aggregateid' AND object_id = OBJECT_ID('dbo.outbox_event'))
BEGIN
    CREATE INDEX idx_aggregateid ON dbo.outbox_event(aggregateid);
    PRINT N'✓ Created index on aggregateid';
END
ELSE
    PRINT N'✓ Index on aggregateid already exists';
GO

-- Composite index for efficient filtering
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_type_created' AND object_id = OBJECT_ID('dbo.outbox_event'))
BEGIN
    CREATE INDEX idx_type_created ON dbo.outbox_event([type], created_at);
    PRINT N'✓ Created composite index on type and created_at';
END
ELSE
    PRINT N'✓ Composite index already exists';
GO

-- ========================================================
-- Sample Event Type Tracking Tables (Optional)
-- ========================================================

-- Sample: Customers table (domain model)
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'customers' AND TABLE_SCHEMA = 'dbo')
BEGIN
    CREATE TABLE dbo.customers (
        id NVARCHAR(50) NOT NULL PRIMARY KEY,
        email NVARCHAR(255) NOT NULL UNIQUE,
        name NVARCHAR(255) NOT NULL,
        status NVARCHAR(50) DEFAULT 'ACTIVE',
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        updated_at DATETIME2 DEFAULT GETUTCDATE()
    );

    PRINT N'✓ Created customers table';
END
ELSE
    PRINT N'✓ customers table already exists';
GO

-- Sample: Orders table (domain model)
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'orders' AND TABLE_SCHEMA = 'dbo')
BEGIN
    CREATE TABLE dbo.orders (
        id NVARCHAR(50) NOT NULL PRIMARY KEY,
        customer_id NVARCHAR(50) NOT NULL,
        amount DECIMAL(19, 2) NOT NULL,
        status NVARCHAR(50) DEFAULT 'PENDING',
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        updated_at DATETIME2 DEFAULT GETUTCDATE(),
        FOREIGN KEY (customer_id) REFERENCES dbo.customers(id)
    );

    PRINT N'✓ Created orders table';
END
ELSE
    PRINT N'✓ orders table already exists';
GO

-- ========================================================
-- Stored Procedures for Common Operations
-- ========================================================

-- Insert sample customer
CREATE OR ALTER PROCEDURE sp_create_customer
    @CustomerId NVARCHAR(50),
    @Email NVARCHAR(255),
    @Name NVARCHAR(255)
AS
BEGIN
    BEGIN TRANSACTION;

    INSERT INTO dbo.customers (id, email, name, status)
    VALUES (@CustomerId, @Email, @Name, 'ACTIVE');

    INSERT INTO dbo.outbox_event (aggregatetype, aggregateid, type, payload)
    VALUES (
        'customers',
        @CustomerId,
        'CREATED',
        JSON_OBJECT(
            'customerId': @CustomerId,
            'email': @Email,
            'name': @Name,
            'status': 'ACTIVE'
        )
    );

    COMMIT TRANSACTION;
END;
GO

-- Insert sample order
CREATE OR ALTER PROCEDURE sp_create_order
    @OrderId NVARCHAR(50),
    @CustomerId NVARCHAR(50),
    @Amount DECIMAL(19, 2)
AS
BEGIN
    BEGIN TRANSACTION;

    INSERT INTO dbo.orders (id, customer_id, amount, status)
    VALUES (@OrderId, @CustomerId, @Amount, 'PENDING');

    INSERT INTO dbo.outbox_event (aggregatetype, aggregateid, type, payload)
    VALUES (
        'orders',
        @OrderId,
        'CREATED',
        JSON_OBJECT(
            'orderId': @OrderId,
            'customerId': @CustomerId,
            'amount': @Amount,
            'status': 'PENDING'
        )
    );

    COMMIT TRANSACTION;
END;
GO

-- ========================================================
-- Views and Statistics
-- ========================================================

-- View: Event statistics
CREATE OR ALTER VIEW vw_outbox_statistics AS
SELECT
    aggregatetype,
    type,
    COUNT(*) as event_count,
    MIN(timestamp) as oldest_event,
    MAX(timestamp) as newest_event
FROM dbo.outbox_event
GROUP BY aggregatetype, type;
GO

-- View: Pending events (not yet published to Kafka)
CREATE OR ALTER VIEW vw_pending_events AS
SELECT
    id,
    aggregatetype,
    aggregateid,
    type,
    created_at
FROM dbo.outbox_event
WHERE created_at > DATEADD(HOUR, -1, GETUTCDATE())
ORDER BY created_at DESC;
GO

PRINT N'========================================================';
PRINT N'✓ Database initialization completed successfully!';
PRINT N'========================================================';
PRINT N'';
PRINT N'Created tables:';
PRINT N'  - outbox_event: Events for CDC processing';
PRINT N'  - customers: Sample customer domain model';
PRINT N'  - orders: Sample order domain model';
PRINT N'';
PRINT N'Indexes created for performance optimization';
PRINT N'';
PRINT N'Available stored procedures:';
PRINT N'  - sp_create_customer: Create customer and publish event';
PRINT N'  - sp_create_order: Create order and publish event';
PRINT N'';
PRINT N'Available views:';
PRINT N'  - vw_outbox_statistics: Event count by type';
PRINT N'  - vw_pending_events: Recent unpublished events';
PRINT N'========================================================';
