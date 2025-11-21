package org.acme.service;

import org.acme.entity.OutboxEvent;
import io.quarkus.logging.Log;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.transaction.Transactional;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;

/**
 * Service for publishing events to the outbox table.
 *
 * This service is used by the application to publish domain events
 * to the outbox table. The events are then captured by Debezium's CDC connector
 * and published to appropriate Kafka topics based on the aggregateType.
 */
@ApplicationScoped
public class OutboxService {

    private final ObjectMapper objectMapper = new ObjectMapper();

    /**
     * Publishes an event to the outbox table.
     *
     * @param aggregateType The type of aggregate (used to determine Kafka topic)
     * @param aggregateId   The ID of the aggregate (used as Kafka message key)
     * @param eventType     The type of event
     * @param eventData     The event data as Object (will be serialized to JSON)
     */
    @Transactional
    public void publishEvent(String aggregateType, String aggregateId, String eventType, Object eventData) {
        try {
            String payload = objectMapper.writeValueAsString(eventData);
            publishEvent(aggregateType, aggregateId, eventType, payload);
        } catch (Exception e) {
            Log.error("Failed to serialize event data", e);
            throw new RuntimeException("Failed to publish event: " + e.getMessage(), e);
        }
    }

    /**
     * Publishes an event to the outbox table with JSON string payload.
     *
     * @param aggregateType The type of aggregate (used to determine Kafka topic)
     * @param aggregateId   The ID of the aggregate (used as Kafka message key)
     * @param eventType     The type of event
     * @param jsonPayload   The event data as JSON string
     */
    @Transactional
    public void publishEvent(String aggregateType, String aggregateId, String eventType, String jsonPayload) {
        OutboxEvent event = new OutboxEvent(aggregateType, aggregateId, eventType, jsonPayload);
        event.persist();
        Log.infof("Event published to outbox: type=%s, aggregateType=%s, aggregateId=%s",
                  eventType, aggregateType, aggregateId);
    }

    /**
     * Creates a simple JSON payload with the given key-value pairs.
     *
     * @param entries Key-value pairs for the payload
     * @return JSON string representation
     */
    public String createPayload(Object... entries) {
        ObjectNode node = objectMapper.createObjectNode();
        for (int i = 0; i < entries.length; i += 2) {
            if (i + 1 < entries.length) {
                String key = (String) entries[i];
                Object value = entries[i + 1];
                if (value instanceof String) {
                    node.put(key, (String) value);
                } else if (value instanceof Integer) {
                    node.put(key, (Integer) value);
                } else if (value instanceof Long) {
                    node.put(key, (Long) value);
                } else if (value instanceof Boolean) {
                    node.put(key, (Boolean) value);
                } else {
                    node.put(key, value.toString());
                }
            }
        }
        try {
            return objectMapper.writeValueAsString(node);
        } catch (Exception e) {
            Log.error("Failed to create payload", e);
            return "{}";
        }
    }
}
