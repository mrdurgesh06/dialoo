package com.narayanix.dialoo.service;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;

/**
 * MSG91 OTP Widget support. The browser / the native app sends and verifies the OTP through its MSG91 widget and
 * receives a JWT access token. This service re-verifies that token server-side with the secret Authkey and returns
 * the mobile number MSG91 itself verified - the mobile number sent by the client is never trusted.
 *
 * <p>Web and mobile use two separate MSG91 widgets (each has its own widgetId + tokenAuth):
 * <ul>
 *   <li>web:    MSG91_WEB_WIDGET_ID    + MSG91_WEB_TOKEN_AUTH</li>
 *   <li>mobile: MSG91_MOBILE_WIDGET_ID + MSG91_MOBILE_TOKEN_AUTH</li>
 *   <li>MSG91_AUTH_KEY (one secret per MSG91 account) is shared and never leaves the server.</li>
 * </ul>
 * Backward compatible: the old MSG91_WIDGET_ID / MSG91_TOKEN_AUTH act as the WEB pair when the new WEB variables are
 * empty, and a platform whose own pair is empty falls back to the web pair (so a deployment that only has the old
 * variables keeps working for both). A platform is enabled when its resolved pair and the Authkey are all set.
 */
@Service
public class Msg91WidgetVerifier {
  /** Which client is asking. Anything other than "mobile" is treated as web. */
  public enum Platform {
    WEB, MOBILE;
    public static Platform of(String raw) {
      String v = raw == null ? "" : raw.trim().toLowerCase();
      return v.equals("mobile") || v.equals("app") || v.equals("android") || v.equals("ios") ? MOBILE : WEB;
    }
    public String wire() { return this == MOBILE ? "mobile" : "web"; }
  }

  private static final Logger log = LoggerFactory.getLogger(Msg91WidgetVerifier.class);
  private static final String VERIFY_URL = "https://control.msg91.com/api/v5/widget/verifyAccessToken";
  private static final long REPLAY_WINDOW_MS = 15 * 60 * 1000L;

  private record Pair(String widgetId, String tokenAuth) {
    boolean complete() { return !widgetId.isBlank() && !tokenAuth.isBlank(); }
  }

  private final Pair web, mobile;
  private final String authKey;
  private final RestClient client = RestClient.builder().build();
  private final Map<String, Long> usedTokens = new ConcurrentHashMap<>();
  /** Durable single-use record (V56). Optional so plain unit tests can build the verifier without a database. */
  private JdbcTemplate db;

  @Autowired(required = false)
  void setDatabase(JdbcTemplate db) { this.db = db; }

  public Msg91WidgetVerifier(
      @Value("${app.otp.msg91.web.widget-id:}") String webWidgetId,
      @Value("${app.otp.msg91.web.token-auth:}") String webTokenAuth,
      @Value("${app.otp.msg91.mobile.widget-id:}") String mobileWidgetId,
      @Value("${app.otp.msg91.mobile.token-auth:}") String mobileTokenAuth,
      @Value("${app.otp.msg91.widget-id:}") String legacyWidgetId,
      @Value("${app.otp.msg91.token-auth:}") String legacyTokenAuth,
      @Value("${app.otp.msg91.auth-key:}") String authKey) {
    Pair w = new Pair(webWidgetId.trim(), webTokenAuth.trim());
    if (!w.complete()) w = new Pair(legacyWidgetId.trim(), legacyTokenAuth.trim());
    Pair m = new Pair(mobileWidgetId.trim(), mobileTokenAuth.trim());
    if (!m.complete()) m = w; // mobile not configured separately -> reuse the web widget
    this.web = w; this.mobile = m; this.authKey = authKey.trim();
  }

  private Pair pair(Platform p) { return p == Platform.MOBILE ? mobile : web; }

  /** Web widget enabled. Used by the admin console (browser only) and as the default everywhere. */
  public boolean enabled() { return enabled(Platform.WEB); }
  public boolean enabled(Platform p) { return !authKey.isBlank() && pair(p).complete(); }
  /** True when at least one platform runs on the widget - the local /otp/request + /otp/verify endpoints are then closed. */
  public boolean anyEnabled() { return enabled(Platform.WEB) || enabled(Platform.MOBILE); }

  /** widgetId and tokenAuth are public by design (MSG91 embeds them in the client); Authkey never leaves the server. */
  public String widgetId(Platform p) { return pair(p).widgetId(); }
  public String tokenAuth(Platform p) { return pair(p).tokenAuth(); }
  public String widgetId() { return widgetId(Platform.WEB); }
  public String tokenAuth() { return tokenAuth(Platform.WEB); }

  /** Returns the verified 10-digit Indian mobile number, or throws IllegalArgumentException. */
  public String verify(String accessToken) { return verify(accessToken, "LOGIN"); }

  /**
   * Verifies the token for one flow (LOGIN, REGISTRATION, PASSWORD_RESET, ADMIN_LOGIN ...). MSG91 tokens carry no
   * purpose of their own, so each token is consumed exactly once, by the first flow that presents it, and that use is
   * recorded in the database: the same token can never be replayed into another flow, another instance or after a restart.
   */
  public String verify(String accessToken, String purpose) {
    if (!anyEnabled()) throw new IllegalStateException("MSG91 OTP widget is not configured on the server");
    if (accessToken == null || accessToken.length() < 20 || accessToken.length() > 4000) throw new IllegalArgumentException("OTP verification failed. Please try again.");
    long now = System.currentTimeMillis();
    usedTokens.values().removeIf(t -> now - t > REPLAY_WINDOW_MS);
    String fingerprint = sha256(accessToken);
    if (usedTokens.putIfAbsent(fingerprint, now) != null) throw new IllegalArgumentException("This OTP was already used. Please request a new OTP.");
    claim(fingerprint, purpose);
    try {
      @SuppressWarnings("unchecked")
      Map<String, Object> res = client.post().uri(VERIFY_URL).contentType(MediaType.APPLICATION_JSON).accept(MediaType.APPLICATION_JSON)
          .body(Map.of("authkey", authKey, "access-token", accessToken)).retrieve().body(Map.class);
      String type = res == null ? "" : String.valueOf(res.get("type"));
      boolean failed = res == null || "error".equalsIgnoreCase(type) || "fail".equalsIgnoreCase(String.valueOf(res.get("status"))) || Boolean.TRUE.equals(res.get("hasError"));
      String digits = res == null || res.get("message") == null ? "" : String.valueOf(res.get("message")).replaceAll("[^0-9]", "");
      if (failed || digits.length() < 10) {
        usedTokens.remove(fingerprint); release(fingerprint);
        log.warn("MSG91 access-token verification rejected: {}", res);
        throw new IllegalArgumentException("OTP verification failed. Please try again.");
      }
      String verified = OtpService.normalize(digits);
      if (db != null) db.update("UPDATE otp_widget_token_uses SET mobile=? WHERE fingerprint=?", verified, fingerprint);
      return verified;
    } catch (RestClientResponseException e) {
      usedTokens.remove(fingerprint); release(fingerprint);
      log.error("MSG91 verifyAccessToken HTTP {}: {}", e.getStatusCode().value(), e.getResponseBodyAsString());
      if (e.getStatusCode().is4xxClientError()) throw new IllegalStateException("MSG91 refused the verification request. Check MSG91_AUTH_KEY and the Authkey IP whitelist (Render outbound IPs).", e);
      throw new IllegalStateException("MSG91 is temporarily unavailable. Please try again.", e);
    }
  }

  private void claim(String fingerprint, String purpose) {
    if (db == null) return;
    try {
      db.update("INSERT INTO otp_widget_token_uses(fingerprint,purpose,used_at) VALUES(?,?,UTC_TIMESTAMP())", fingerprint, purpose);
    } catch (DuplicateKeyException used) {
      throw new IllegalArgumentException("This OTP was already used. Please request a new OTP.");
    }
  }

  private void release(String fingerprint) {
    if (db != null) db.update("DELETE FROM otp_widget_token_uses WHERE fingerprint=? AND mobile IS NULL", fingerprint);
  }

  private static String sha256(String s) {
    try { return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(s.getBytes(StandardCharsets.UTF_8))); }
    catch (Exception e) { throw new IllegalStateException(e); }
  }
}
