package com.narayanix.dialoo.service;

import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Sets a new password for the account behind a mobile number that has already been verified
 * (by the server OTP or by the MSG91 widget), and signs that account out everywhere.
 */
@Service
public class PasswordResetService {
  private final JdbcTemplate db;
  private final PasswordEncoder encoder;

  public PasswordResetService(JdbcTemplate db, PasswordEncoder encoder) { this.db = db; this.encoder = encoder; }

  /** Returns the user id whose password was changed. */
  @Transactional
  public long resetForVerifiedMobile(String verifiedMobile, String newPassword) {
    String mobile = OtpService.normalize(verifiedMobile);
    List<Map<String, Object>> accounts = db.queryForList(
        "SELECT id FROM users WHERE phone IN (?,?,?,?) AND enabled=TRUE ORDER BY id LIMIT 1",
        mobile, "+91" + mobile, "91" + mobile, "0" + mobile);
    if (accounts.isEmpty()) throw new IllegalArgumentException("No active account found for this mobile number.");
    long userId = ((Number) accounts.get(0).get("id")).longValue();
    db.update("UPDATE users SET password_hash=? WHERE id=?", encoder.encode(newPassword), userId);
    db.update("UPDATE refresh_tokens SET revoked_at=UTC_TIMESTAMP() WHERE user_id=? AND revoked_at IS NULL", userId);
    return userId;
  }
}
