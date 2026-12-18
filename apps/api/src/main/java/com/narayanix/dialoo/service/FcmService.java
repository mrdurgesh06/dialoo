package com.narayanix.dialoo.service;

import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.messaging.AndroidConfig;
import com.google.firebase.messaging.AndroidNotification;
import com.google.firebase.messaging.ApnsConfig;
import com.google.firebase.messaging.Aps;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingException;
import com.google.firebase.messaging.Message;
import com.google.firebase.messaging.MessagingErrorCode;
import com.google.firebase.messaging.Notification;
import jakarta.annotation.PostConstruct;
import jakarta.annotation.PreDestroy;
import java.io.ByteArrayInputStream;
import java.io.FileInputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/**
 * Firebase Cloud Messaging sender. Disabled (and harmless) until credentials are configured:
 *   FIREBASE_SERVICE_ACCOUNT_JSON = the service-account JSON (raw or base64)   or   FIREBASE_CREDENTIALS_PATH = a secret-file path (Render secret file).
 * Delivery is asynchronous, never blocks or fails the business transaction, cleans up dead tokens, retries transient errors,
 * and writes one notification_deliveries row per attempted device. Payloads carry ids and a target screen only.
 */
@Service
public class FcmService {
  private static final Logger log = LoggerFactory.getLogger(FcmService.class);
  public static final String CHANNEL_ID = "dialoo_booking";

  private final JdbcTemplate db;
  private final ExecutorService pool = Executors.newFixedThreadPool(2, r -> { Thread t = new Thread(r, "fcm-sender"); t.setDaemon(true); return t; });
  @Value("${FIREBASE_SERVICE_ACCOUNT_JSON:}") private String credentialsJson;
  @Value("${FIREBASE_CREDENTIALS_PATH:}") private String credentialsPath;
  private volatile boolean enabled;

  public FcmService(JdbcTemplate db) { this.db = db; }

  @PostConstruct void init() {
    try (InputStream in = open()) {
      if (in == null) { log.info("FCM disabled: set FIREBASE_SERVICE_ACCOUNT_JSON or FIREBASE_CREDENTIALS_PATH to enable push notifications."); return; }
      if (FirebaseApp.getApps().isEmpty()) FirebaseApp.initializeApp(FirebaseOptions.builder().setCredentials(GoogleCredentials.fromStream(in)).build());
      enabled = true;
      log.info("FCM enabled.");
    } catch (Exception e) {
      log.error("FCM could not be initialised - push is OFF, in-app notifications still work: {}", e.getClass().getSimpleName());
    }
  }

  private InputStream open() throws Exception {
    if (credentialsJson != null && !credentialsJson.isBlank()) {
      String raw = credentialsJson.trim();
      byte[] bytes = raw.startsWith("{") ? raw.getBytes(StandardCharsets.UTF_8) : Base64.getDecoder().decode(raw);
      return new ByteArrayInputStream(bytes);
    }
    if (credentialsPath != null && !credentialsPath.isBlank()) return new FileInputStream(credentialsPath.trim());
    return null;
  }

  @PreDestroy void stop() { pool.shutdown(); }
  public boolean isEnabled() { return enabled; }

  /** Queues a push for one stored notification. Call only AFTER the surrounding transaction committed. */
  public void dispatch(long userId, long notificationId, String type, String audience, String title, String body, String entityType, Long entityId, String priority) {
    if ("ADMIN".equals(audience)) return;
    if (!enabled) { log.warn("FCM disabled; notification {} not dispatched", notificationId); return; }
    pool.execute(() -> {
      try { deliver(userId, notificationId, type, audience, title, body, entityType, entityId, priority); }
      catch (Exception e) { log.warn("Push dispatch failed for notification {}: {}", notificationId, e.getClass().getSimpleName()); }
    });
  }

  private void deliver(long userId, long notificationId, String type, String audience, String title, String body, String entityType, Long entityId, String priority) {
    String actor = "PROVIDER".equals(audience) ? "PROVIDER" : "CUSTOMER";
    List<Map<String, Object>> tokens = db.queryForList(
      """
      SELECT d.id,d.token,d.language,i.operation_revision FROM device_tokens d
      LEFT JOIN push_installations i ON i.installation_hash=d.installation_hash
      WHERE d.user_id=? AND d.disabled_at IS NULL AND (d.actor IS NULL OR d.actor=?)
        AND d.platform IN ('ANDROID','IOS')
      """, userId, actor);
    log.info("FCM notification {} eligible devices: {}", notificationId, tokens.size());
    if (tokens.isEmpty()) return;
    List<String> prefs = db.queryForList("SELECT preferred_language FROM users WHERE id=?", String.class, userId);
    String userLang = prefs.isEmpty() ? null : prefs.get(0);

    for (Map<String, Object> t : tokens) {
      long tokenId = ((Number) t.get("id")).longValue();
      String lang = userLang != null ? userLang : (t.get("language") == null ? "en" : String.valueOf(t.get("language")));
      PushTemplates.Text tx = PushTemplates.find(type, audience, lang);
      Number revision = (Number) t.get("operation_revision");
      String t1 = revision != null ? "Dialoo" : tx != null ? tx.title() : title;
      String b1 = revision != null ? ("hi".equals(lang) ? "आपकी नई सूचना है।" : "You have a new notification.") :
          tx != null ? tx.body() : body;

      Map<String, String> data = new HashMap<>();
      data.put("notificationId", String.valueOf(notificationId));
      data.put("type", type);
      data.put("targetScreen", PushTemplates.targetScreen(type, audience));
      data.put("timestamp", String.valueOf(System.currentTimeMillis()));
      if (revision == null && "BOOKING".equals(entityType) && entityId != null) data.put("bookingId", String.valueOf(entityId));

      Message msg = Message.builder().setToken(String.valueOf(t.get("token")))
        .setNotification(Notification.builder().setTitle(t1).setBody(b1).build())
        .putAllData(data)
        .setAndroidConfig(AndroidConfig.builder()
          .setPriority("HIGH".equals(priority) ? AndroidConfig.Priority.HIGH : AndroidConfig.Priority.NORMAL)
          .setNotification(AndroidNotification.builder().setChannelId(CHANNEL_ID).build()).build())
        .setApnsConfig(ApnsConfig.builder().setAps(Aps.builder().setSound("default").build()).build())
        .build();
      send(msg, notificationId, tokenId, userId, actor, revision);
    }
  }

  private void send(Message msg, long notificationId, long tokenId, long userId, String actor, Number revision) {
    int attempt = 0;
    while (true) {
      attempt++;
      if (db.queryForList("""
          SELECT d.id FROM device_tokens d LEFT JOIN push_installations i ON i.installation_hash=d.installation_hash
          WHERE d.id=? AND d.user_id=? AND d.disabled_at IS NULL AND (d.actor IS NULL OR d.actor=?)
            AND i.operation_revision <=> ?
          """, tokenId, userId, actor, revision).isEmpty()) return;
      try {
        FirebaseMessaging.getInstance().send(msg);
        record(notificationId, tokenId, "SENT", attempt, null);
        log.info("FCM accepted notification {} device {}", notificationId, tokenId);
        return;
      } catch (FirebaseMessagingException e) {
        MessagingErrorCode c = e.getMessagingErrorCode();
        log.warn("FCM notification {} device {} error {}", notificationId, tokenId, c);
        if (c == MessagingErrorCode.UNREGISTERED || c == MessagingErrorCode.SENDER_ID_MISMATCH) {
          db.update("""
              UPDATE device_tokens d LEFT JOIN push_installations i ON i.installation_hash=d.installation_hash
              SET d.disabled_at=UTC_TIMESTAMP()
              WHERE d.id=? AND d.user_id=? AND (d.actor IS NULL OR d.actor=?) AND i.operation_revision <=> ?
              """, tokenId, userId, actor, revision);
          record(notificationId, tokenId, "INVALID_TOKEN", attempt, String.valueOf(c));
          return;
        }
        boolean transientError = c == MessagingErrorCode.UNAVAILABLE || c == MessagingErrorCode.INTERNAL || c == MessagingErrorCode.QUOTA_EXCEEDED;
        if (transientError && attempt < 3) {
          try { Thread.sleep(500L * attempt * attempt); } catch (InterruptedException ie) { Thread.currentThread().interrupt(); return; }
          continue;
        }
        record(notificationId, tokenId, "FAILED", attempt, String.valueOf(c));
        return;
      } catch (RuntimeException e) {
        record(notificationId, tokenId, "FAILED", attempt, clip(e.getClass().getSimpleName()));
        return;
      }
    }
  }

  private void record(long notificationId, long tokenId, String status, int attempts, String error) {
    try { db.update("INSERT INTO notification_deliveries(notification_id,device_token_id,status,attempts,error) VALUES(?,?,?,?,?)", notificationId, tokenId, status, attempts, clip(error)); }
    catch (RuntimeException e) { log.debug("delivery log skipped: {}", e.getClass().getSimpleName()); }
  }

  private static String clip(String s) { return s == null ? null : s.substring(0, Math.min(255, s.length())); }
}
