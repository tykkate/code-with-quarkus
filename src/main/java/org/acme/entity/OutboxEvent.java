package org.acme.entity;

import io.quarkus.hibernate.orm.panache.PanacheEntity;
import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;

/**
 * Outbox event entity following Debezium's outbox pattern.
 *
 * This table is monitored by Debezium's CDC connector to capture changes
 * and route them to Kafka topics.
 *
 * Table structure aligns with Debezium's default outbox event router expectations:
 * - id: Unique event identifier (becomes Kafka message header)
 * - aggregatetype: Used to determine the Kafka topic (outbox.event.{aggregatetype})
 * - aggregateid: Becomes the Kafka message key (ensures ordering per partition)
 * - type: Event type descriptor
 * - payload: Event data as JSON
 * - timestamp: Event creation timestamp
 */
@Entity
@Table(name = "outbox_event")
public class OutboxEvent extends PanacheEntity {

    @Column(name = "id", nullable = false, unique = true)
    private UUID eventId = UUID.randomUUID();

    @Column(name = "aggregatetype", nullable = false, length = 255)
    private String aggregateType;

    @Column(name = "aggregateid", nullable = false, length = 255)
    private String aggregateId;

    @Column(name = "type", nullable = false, length = 255)
    private String eventType;

    @Column(name = "payload", nullable = false, columnDefinition = "NVARCHAR(MAX)")
    private String payload;

    @Column(name = "timestamp")
    private Long eventTimestamp;

    public OutboxEvent() {
    }

    public OutboxEvent(String aggregateType, String aggregateId, String eventType, String payload) {
        this.eventId = UUID.randomUUID();
        this.aggregateType = aggregateType;
        this.aggregateId = aggregateId;
        this.eventType = eventType;
        this.payload = payload;
        this.eventTimestamp = System.currentTimeMillis();
    }

    // Getters and Setters
    public UUID getEventId() {
        return eventId;
    }

    public void setEventId(UUID eventId) {
        this.eventId = eventId;
    }

    public String getAggregateType() {
        return aggregateType;
    }

    public void setAggregateType(String aggregateType) {
        this.aggregateType = aggregateType;
    }

    public String getAggregateId() {
        return aggregateId;
    }

    public void setAggregateId(String aggregateId) {
        this.aggregateId = aggregateId;
    }

    public String getEventType() {
        return eventType;
    }

    public void setEventType(String eventType) {
        this.eventType = eventType;
    }

    public String getPayload() {
        return payload;
    }

    public void setPayload(String payload) {
        this.payload = payload;
    }

    public Long getEventTimestamp() {
        return eventTimestamp;
    }

    public void setEventTimestamp(Long eventTimestamp) {
        this.eventTimestamp = eventTimestamp;
    }

    @Override
    public String toString() {
        return "OutboxEvent{" +
                "eventId=" + eventId +
                ", aggregateType='" + aggregateType + '\'' +
                ", aggregateId='" + aggregateId + '\'' +
                ", eventType='" + eventType + '\'' +
                ", payload='" + payload + '\'' +
                ", eventTimestamp=" + eventTimestamp +
                '}';
    }
}
