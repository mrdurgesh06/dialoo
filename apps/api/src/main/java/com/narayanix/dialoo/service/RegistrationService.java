package com.narayanix.dialoo.service;

import jakarta.servlet.http.HttpServletRequest;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Base64;
import java.util.HashMap;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Verified sign-up: details are validated and held in a registration session, a REGISTRATION OTP is sent to the
 * mobile number, and only after that OTP is verified is the account created (or a legacy incomplete account for the
 * same number completed in place, keeping its bookings and history). Nothing is activated before the OTP.
 */
@Service
public class RegistrationService {
  public static final String PURPOSE = "REGISTRATION";
  static final int SESSION_MINUTES = 30;
  private static final String EMAIL = "^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$";

  public record Start(String fullName, String mobile, String email, String password, String confirmPassword,
      Boolean acceptedTerms, String actor) {}

  private final JdbcTemplate db;
  private final PasswordEncoder encoder;
  private final OtpService otp;
  private final Msg91WidgetVerifier widget;
  private final AuthAccounts accounts;
  private final AuditService audit;
  private final TransactionTemplate tx;
  private final SecureRandom random = new SecureRandom();

  public RegistrationService(JdbcTemplate db, PasswordEncoder encoder, OtpService otp, Msg91WidgetVerifier widget,
      AuthAccounts accounts, AuditService audit, TransactionTemplate tx) {
    this.db = db; this.encoder = encoder; this.otp = otp; this.widget = widget; this.accounts = accounts; this.audit = audit; this.tx = tx;
  }

  static String actorOf(String requested) {
    return "PROVIDER".equalsIgnoreCase(requested == null ? "" : requested.trim()) ? "PROVIDER" : "CUSTOMER";
  }

  /** Normalizes and validates the person's name: 2-120 characters, letters required, never the legacy placeholder. */
  public static String cleanName(String raw) {
    String name = raw == null ? "" : raw.strip().replaceAll("\\s+", " ");
    if (name.length() < 2 || name.length() > 120) throw new IllegalArgumentException("Enter your full name (2 to 120 characters).");
    if (!name.matches(".*\\p{L}.*")) throw new IllegalArgumentException("Enter your full name (2 to 120 characters).");
    if (name.equalsIgnoreCase("Dialoo User")) throw new IllegalArgumentException("Enter your own full name.");
    return name;
  }

  /** Optional email: blank means none; otherwise it must look like an address. Returned lower-cased. */
  public static String cleanEmail(String raw) {
    if (raw == null || raw.isBlank()) return null;
    String email = raw.strip().toLowerCase(java.util.Locale.ROOT);
    if (email.length() > 190 || !email.matches(EMAIL)) throw new IllegalArgumentException("Enter a valid email address.");
    return email;
  }

  /** Step 1: validate, check for duplicates, hold the details and send the REGISTRATION OTP. */
  public Map<String, Object> start(Start r, String ip, boolean widgetMode) {
    if (!Boolean.TRUE.equals(r.acceptedTerms())) throw new IllegalArgumentException("Please accept the Terms of Use and Privacy Policy to continue.");
    String name = cleanName(r.fullName());
    String mobile = OtpService.normalize(r.mobile());
    String email = cleanEmail(r.email());
    if (r.password() == null || !r.password().equals(r.confirmPassword())) throw new IllegalArgumentException("Passwords do not match.");
    PasswordPolicy.checkAccount(r.password(), mobile);
    var existing = accounts.byMobile(mobile);
    if (existing.isPresent()) {
      if (!existing.get().enabled()) throw AuthFlowException.disabled();
      if (existing.get().staff() || !existing.get().incomplete()) throw AuthFlowException.alreadyRegistered();
    }
    Long keepId = existing.map(AuthAccounts.Account::id).orElse(null);
    if (email != null && !db.queryForList("SELECT id FROM users WHERE LOWER(email)=? AND (? IS NULL OR id<>?)", email, keepId, keepId).isEmpty())
      throw new AuthFlowException(409, "EMAIL_TAKEN", "This email address is already used by another account.");

    byte[] raw = new byte[24]; random.nextBytes(raw);
    String token = Base64.getUrlEncoder().withoutPadding().encodeToString(raw);
    // Only the newest sign-up for a number stays open.
    db.update("UPDATE registration_sessions SET status='CANCELLED' WHERE mobile=? AND status='PENDING'", mobile);
    db.update("""
        INSERT INTO registration_sessions(token_hash,mobile,full_name,email,password_hash,actor,terms_version,request_ip,expires_at)
        VALUES(?,?,?,?,?,?,?,?,DATE_ADD(UTC_TIMESTAMP(), INTERVAL ? MINUTE))
        """, sha256(token), mobile, name, email, encoder.encode(r.password()), actorOf(r.actor()), com.narayanix.dialoo.controller.AuthController.TERMS_VERSION, ip, SESSION_MINUTES);
    Map<String, Object> out = new HashMap<>();
    out.put("registrationId", token);
    out.put("mobile", mobile);
    out.put("sessionExpiresInSeconds", SESSION_MINUTES * 60);
    out.putAll(sendCode(mobile, ip, widgetMode));
    return out;
  }

  /** Sends a new REGISTRATION OTP for an open sign-up (resend cooldown and rate limits apply). */
  public Map<String, Object> resend(String registrationId, String ip, boolean widgetMode) {
    var s = open(registrationId);
    return sendCode((String) s.get("mobile"), ip, widgetMode);
  }

  /** What the client needs to resume an open sign-up after a reload. */
  public Map<String, Object> status(String registrationId) {
    var s = open(registrationId);
    String m = (String) s.get("mobile");
    return Map.of("mobile", m, "maskedMobile", "+91 " + m.substring(0, 2) + "xxxxxx" + m.substring(8),
        "fullName", s.get("full_name"), "actor", s.get("actor"), "sessionExpiresInSeconds", ((Number) s.get("seconds_left")).intValue());
  }

  private Map<String, Object> sendCode(String mobile, String ip, boolean widgetMode) {
    Map<String, Object> out = new HashMap<>();
    if (widgetMode) {
      // The client's MSG91 widget sends and checks the code; the server re-verifies the widget token at /verify.
      out.put("otpMode", "msg91-widget");
      out.put("expiresInSeconds", 300);
      out.put("resendInSeconds", 30);
      return out;
    }
    var issued = otp.request(mobile, ip, PURPOSE);
    out.put("otpMode", "local");
    out.put("expiresInSeconds", issued.expiresInSeconds());
    out.put("resendInSeconds", issued.resendInSeconds());
    if (issued.devOtp() != null) out.put("devOtp", issued.devOtp());
    return out;
  }

  /**
   * Step 2: verify the REGISTRATION OTP (server code or MSG91 widget token for the same number), then create the
   * account and sign in. The OTP is checked outside the account transaction so failed attempts are always counted.
   */
  public Map<String, Object> verify(String registrationId, String code, String accessToken, HttpServletRequest req) {
    var s = open(registrationId);
    String mobile = (String) s.get("mobile");
    String verified;
    if (accessToken != null && !accessToken.isBlank()) {
      verified = widget.verify(accessToken, PURPOSE);
      if (!mobile.equals(verified)) throw new IllegalArgumentException("The verified number does not match this sign-up. Please start again.");
    } else {
      verified = otp.verify(mobile, code, PURPOSE);
    }
    long sessionId = ((Number) s.get("id")).longValue();
    Long userId = tx.execute(status -> createAccount(sessionId, verified));
    String actor = (String) s.get("actor");
    audit.log(userId, "AUTH_REGISTER", "USER", String.valueOf(userId), "actor=" + actor, req.getRemoteAddr());
    Map<String, Object> out = new HashMap<>(accounts.signIn(accounts.byId(userId).phone(), actor, req));
    out.put("isNewUser", true);
    return out;
  }

  private Long createAccount(long sessionId, String mobile) {
    var rows = db.queryForList("""
        SELECT full_name,email,password_hash,terms_version FROM registration_sessions
        WHERE id=? AND status='PENDING' AND expires_at>UTC_TIMESTAMP() FOR UPDATE
        """, sessionId);
    if (rows.isEmpty()) throw new AuthFlowException(410, "REGISTRATION_EXPIRED", "This sign-up has expired. Please start again.");
    var s = rows.get(0);
    var existing = accounts.byMobile(mobile);
    long userId;
    try {
      if (existing.isPresent()) {
        var a = existing.get();
        if (!a.enabled()) throw AuthFlowException.disabled();
        if (a.staff() || !a.incomplete()) throw AuthFlowException.alreadyRegistered();
        // Legacy OTP-only account for this number: complete it in place so bookings, payments and reviews stay attached.
        db.update("""
            UPDATE users SET full_name=?, email=COALESCE(?,email), password_hash=?, password_changed_at=UTC_TIMESTAMP(),
              registration_status='COMPLETE', phone_verified_at=UTC_TIMESTAMP(), profile_completed_at=UTC_TIMESTAMP(),
              terms_version=?, terms_accepted_at=UTC_TIMESTAMP()
            WHERE id=? AND registration_status='INCOMPLETE'
            """, s.get("full_name"), s.get("email"), s.get("password_hash"), s.get("terms_version"), a.id());
        userId = a.id();
      } else {
        db.update("""
            INSERT INTO users(full_name,phone,email,password_hash,role,public_id,registration_status,phone_verified_at,
              profile_completed_at,terms_version,terms_accepted_at,password_changed_at)
            VALUES(?,?,?,?,'CUSTOMER',UPPER(SUBSTRING(REPLACE(UUID(),'-',''),1,26)),'COMPLETE',UTC_TIMESTAMP(),
              UTC_TIMESTAMP(),?,UTC_TIMESTAMP(),UTC_TIMESTAMP())
            """, s.get("full_name"), mobile, s.get("email"), s.get("password_hash"), s.get("terms_version"));
        userId = db.queryForObject("SELECT id FROM users WHERE phone=?", Long.class, mobile);
      }
    } catch (DuplicateKeyException race) {
      // Another sign-up for the same number or email finished first.
      throw new AuthFlowException(409, "ALREADY_REGISTERED", "This mobile number or email is already registered. Please log in.");
    }
    db.update("UPDATE registration_sessions SET status='COMPLETED', user_id=?, completed_at=UTC_TIMESTAMP(), password_hash='' WHERE id=?", userId, sessionId);
    return userId;
  }

  private Map<String, Object> open(String registrationId) {
    if (registrationId == null || registrationId.length() < 20 || registrationId.length() > 64)
      throw new AuthFlowException(410, "REGISTRATION_EXPIRED", "This sign-up has expired. Please start again.");
    List<Map<String, Object>> rows = db.queryForList("""
        SELECT id,mobile,full_name,actor,TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),expires_at) AS seconds_left
        FROM registration_sessions WHERE token_hash=? AND status='PENDING' AND expires_at>UTC_TIMESTAMP()
        """, sha256(registrationId));
    if (rows.isEmpty()) throw new AuthFlowException(410, "REGISTRATION_EXPIRED", "This sign-up has expired. Please start again.");
    return rows.get(0);
  }

  static String sha256(String s) {
    try { return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(s.getBytes(StandardCharsets.UTF_8))); }
    catch (Exception e) { throw new IllegalStateException(e); }
  }
}
