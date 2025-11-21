package org.acme;

import io.quarkus.runtime.StartupEvent;
import io.quarkus.logging.Log;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.event.Observes;
import jakarta.inject.Inject;
import org.acme.service.OutboxService;

/**
 * Main application class for Quarkus CDC Application using Debezium, Kafka, and SQL Server.
 *
 * This application demonstrates the outbox pattern for reliable event publishing.
 * Instead of publishing events directly to Kafka, events are first written to an
 * outbox table in SQL Server. Debezium then captures changes to this table and
 * publishes events to Kafka topics.
 *
 * Architecture:
 * 1. Application writes events to outbox table (local transaction)
 * 2. Debezium CDC connector detects changes in outbox table
 * 3. Debezium publishes events to Kafka (outbox.event.{aggregateType})
 * 4. ChangeEventHandler consumes events from Kafka and processes them
 */
@ApplicationScoped
public class MyMessagingApplication {

    @Inject
    OutboxService outboxService;

    /**
     * Called on application startup.
     * Demonstrates publishing sample events to the outbox table.
     */
    void onStart(@Observes StartupEvent ev) {
        Log.info("========== Quarkus CDC Application Starting ==========");
        Log.info("Application is ready to process Change Data Capture events");
        Log.info("Outbox pattern enabled: Events written to database, captured by Debezium, published to Kafka");
        Log.info("=====================================================");

        // Publish sample events for demonstration
        publishSampleEvents();
    }

    /**
     * Publishes sample events to the outbox table for demonstration.
     */
    private void publishSampleEvents() {
        Log.info("Publishing sample events to outbox table...");

        try {
            // Example 1: Customer Created Event
            String customerPayload = outboxService.createPayload(
                "customerId", "CUST-001",
                "email", "john@example.com",
                "name", "John Doe",
                "status", "ACTIVE"
            );
            outboxService.publishEvent("customers", "CUST-001", "CREATED", customerPayload);

            // Example 2: Order Created Event
            String orderPayload = outboxService.createPayload(
                "orderId", "ORD-001",
                "customerId", "CUST-001",
                "amount", 299.99,
                "status", "PENDING"
            );
            outboxService.publishEvent("orders", "ORD-001", "CREATED", orderPayload);

            // Example 3: Order Updated Event
            String updatePayload = outboxService.createPayload(
                "orderId", "ORD-001",
                "status", "SHIPPED",
                "trackingNumber", "TRACK-123456"
            );
            outboxService.publishEvent("orders", "ORD-001", "UPDATED", updatePayload);

            Log.info("Sample events published successfully");
            Log.info("Expected Kafka topics: outbox.event.customers, outbox.event.orders");
            Log.info("Watch the logs to see ChangeEventHandler processing the CDC events");

        } catch (Exception e) {
            Log.error("Error publishing sample events", e);
        }
    }
}

