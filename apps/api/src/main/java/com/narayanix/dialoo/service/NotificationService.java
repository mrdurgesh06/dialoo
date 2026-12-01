package com.narayanix.dialoo.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.sql.PreparedStatement;
import java.sql.Statement;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.jdbc.support.KeyHolder;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * Event-driven notifications (SRS 29). A business action calls one method here; this class fans out to the
 * customer, the provider and every active admin/support user, and records a domain event for future queue/push workers.
 */
@Service
public class NotificationService {
  private static final Logger log = LoggerFactory.getLogger(NotificationService.class);
  private final JdbcTemplate db; private final ObjectMapper json; private final FcmService fcm; private final SimpMessagingTemplate ws;
  public NotificationService(JdbcTemplate db, ObjectMapper json, FcmService fcm, SimpMessagingTemplate ws) { this.db = db; this.json = json; this.fcm = fcm; this.ws = ws; }

  /**
   * Stores the in-app notification, then - only after the surrounding transaction committed - sends the FCM push and a lightweight
   * WebSocket "something changed" event on /user/queue/bookings. A booking notification of the same type for the same booking is stored
   * once (dedupe_key), so a retried transition can neither duplicate the list entry nor the push.
   */
  public void toUser(Long userId, String type, String title, String body, String entityType, Long entityId, String audience, String priority) {
    if (userId == null) return;
    String dedupe = "BOOKING".equals(entityType) && entityId != null && !"CHAT_MESSAGE".equals(type) ? type + ":" + entityId : null;
    final String t = clip(title, 160), b = clip(body, 500);
    KeyHolder kh = new GeneratedKeyHolder();
    int n = db.update(con -> {
      PreparedStatement ps = con.prepareStatement("INSERT IGNORE INTO notifications(user_id,type,title,body,entity_type,entity_id,audience,priority,dedupe_key) VALUES(?,?,?,?,?,?,?,?,?)", Statement.RETURN_GENERATED_KEYS);
      ps.setLong(1, userId); ps.setString(2, type); ps.setString(3, t); ps.setString(4, b); ps.setString(5, entityType);
      if (entityId == null) ps.setNull(6, java.sql.Types.BIGINT); else ps.setLong(6, entityId);
      ps.setString(7, audience); ps.setString(8, priority); ps.setString(9, dedupe);
      return ps;
    }, kh);
    if (n == 0 || kh.getKey() == null) return;          // duplicate: already stored and already pushed
    final long notificationId = kh.getKey().longValue();
    if ("ADMIN".equals(audience)) return;
    afterCommit(() -> {
      fcm.dispatch(userId, notificationId, type, audience, t, b, entityType, entityId, priority);
      publishUserEvent(userId, notificationId, type, entityType, entityId);
    });
  }

  private void publishUserEvent(long userId, long notificationId, String type, String entityType, Long entityId) {
    try {
      List<String> phones = db.queryForList("SELECT phone FROM users WHERE id=?", String.class, userId);
      if (phones.isEmpty()) return;
      Map<String, Object> ev = new LinkedHashMap<>();
      ev.put("type", type); ev.put("notificationId", notificationId); ev.put("ts", System.currentTimeMillis());
      if ("BOOKING".equals(entityType) && entityId != null) ev.put("bookingId", entityId);
      ws.convertAndSendToUser(phones.get(0), "/queue/bookings", ev);      // WsUser.getName() is the phone number
    } catch (RuntimeException e) { log.debug("user event skipped: {}", e.getMessage()); }
  }

  private static void afterCommit(Runnable r) {
    if (TransactionSynchronizationManager.isSynchronizationActive()) {
      TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() { @Override public void afterCommit() { r.run(); } });
    } else r.run();
  }

  public void toStaff(String type, String title, String body, String entityType, Long entityId, String priority) {
    List<Long> staff = db.queryForList("SELECT id FROM users WHERE role IN ('ADMIN','SUPER_ADMIN','SUPPORT') AND enabled=TRUE", Long.class);
    for (Long id : staff) toUser(id, type, title, body, entityType, entityId, "ADMIN", priority);
  }

  /** One call = customer + provider + all admins are told about a booking event. */
  public void bookingEvent(long bookingId, String eventType, String customerMsg, String providerMsg, String adminMsg, String title) {
    Map<String, Object> b = db.queryForMap(
      "SELECT b.booking_code, b.customer_id, p.user_id AS provider_user_id FROM bookings b JOIN providers p ON p.id=b.provider_id WHERE b.id=?", bookingId);
    long customerId = ((Number) b.get("customer_id")).longValue();
    long providerUserId = ((Number) b.get("provider_user_id")).longValue();
    String priority = eventType.equals("BOOKING_REQUESTED") || eventType.equals("BOOKING_CANCELLED") ? "HIGH" : "NORMAL";
    toUser(customerId, eventType, title, customerMsg, "BOOKING", bookingId, "USER", priority);
    toUser(providerUserId, eventType, title, providerMsg, "BOOKING", bookingId, "PROVIDER", priority);
    toStaff(eventType, title, adminMsg, "BOOKING", bookingId, priority);
    recordEvent(eventType, "BOOKING", bookingId, Map.of("bookingCode", String.valueOf(b.get("booking_code"))));
  }

  public int broadcast(String audience, String title, String body, long adminId) {
    String where = switch (audience) {
      case "CUSTOMERS" -> "role='CUSTOMER'";
      case "PROVIDERS" -> "role IN ('PROVIDER','BUSINESS')";
      case "ADMINS" -> "role IN ('ADMIN','SUPER_ADMIN','SUPPORT')";
      default -> "1=1";
    };
    int n = db.update("INSERT INTO notifications(user_id,type,title,body,audience,priority) SELECT id,'BROADCAST',?,?,'BROADCAST','NORMAL' FROM users WHERE enabled=TRUE AND " + where,
      clip(title, 160), clip(body, 500));
    db.update("INSERT INTO notification_broadcasts(title,body,audience,recipients,created_by) VALUES(?,?,?,?,?)", clip(title, 160), clip(body, 500), audience, n, adminId);
    return n;
  }

  public void recordEvent(String type, String aggregate, long id, Map<String, Object> payload) {
    try {
      db.update("INSERT INTO domain_events(event_type,aggregate_type,aggregate_id,payload) VALUES(?,?,?,?)", type, aggregate, id, json.writeValueAsString(payload));
    } catch (Exception e) { log.warn("Could not record domain event {}: {}", type, e.getMessage()); }
  }

  private static String clip(String s, int n) { return s == null ? null : s.substring(0, Math.min(n, s.length())); }
}
