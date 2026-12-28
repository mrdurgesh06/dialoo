package com.narayanix.dialoo.service;

import jakarta.servlet.http.HttpServletRequest;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/** Account lookup by mobile number and the sign-in response shared by login, OTP login and registration. */
@Service
public class AuthAccounts {
  public static final String COMPLETE = "COMPLETE";
  public static final String INCOMPLETE = "INCOMPLETE";
  private static final java.util.Set<String> STAFF = java.util.Set.of("ADMIN", "SUPER_ADMIN", "SUPPORT");

  public record Account(long id, String phone, String fullName, String email, String role, boolean enabled,
      String registrationStatus, boolean hasPassword) {
    public boolean staff() { return STAFF.contains(role); }
    public boolean incomplete() { return INCOMPLETE.equals(registrationStatus); }
  }

  private final JdbcTemplate db;
  private final TokenService tokens;

  public AuthAccounts(JdbcTemplate db, TokenService tokens) { this.db = db; this.tokens = tokens; }

  /** Finds the account for a normalized 10-digit mobile, also matching legacy +91 / 91 / 0 prefixed rows. */
  public Optional<Account> byMobile(String mobile) {
    List<Map<String, Object>> rows = db.queryForList("""
        SELECT id,phone,full_name,email,role,enabled,registration_status,password_hash IS NOT NULL AS has_password
        FROM users WHERE phone IN (?,?,?,?) ORDER BY id LIMIT 1
        """, mobile, "+91" + mobile, "91" + mobile, "0" + mobile);
    return rows.isEmpty() ? Optional.empty() : Optional.of(map(rows.get(0)));
  }

  public Account byId(long id) { return map(db.queryForMap("""
      SELECT id,phone,full_name,email,role,enabled,registration_status,password_hash IS NOT NULL AS has_password
      FROM users WHERE id=?
      """, id)); }

  public Account byPhone(String phone) { return map(db.queryForMap("""
      SELECT id,phone,full_name,email,role,enabled,registration_status,password_hash IS NOT NULL AS has_password
      FROM users WHERE phone=?
      """, phone)); }

  private static Account map(Map<String, Object> r) {
    return new Account(((Number) r.get("id")).longValue(), (String) r.get("phone"), (String) r.get("full_name"),
        (String) r.get("email"), (String) r.get("role"), Boolean.TRUE.equals(r.get("enabled")) || Integer.valueOf(1).equals(r.get("enabled")),
        (String) r.get("registration_status"), truthy(r.get("has_password")));
  }

  private static boolean truthy(Object v) {
    return Boolean.TRUE.equals(v) || (v instanceof Number n && n.intValue() != 0);
  }

  /**
   * Account that may start an OTP or password sign-in. Unknown numbers are told to register (sign-in never creates
   * accounts), disabled accounts are refused, and staff are sent to the admin console.
   */
  public Account requireSignInAccount(String mobile) {
    Account a = byMobile(mobile).orElseThrow(AuthFlowException::notRegistered);
    if (!a.enabled()) throw AuthFlowException.disabled();
    if (a.staff()) throw new IllegalArgumentException("Staff accounts must sign in from the secure admin console.");
    return a;
  }

  /**
   * Issues a session bound to one side of Dialoo. {@code needsCompletion} tells the client that this is a legacy
   * account that must complete its profile before anything else works (the server enforces it as well).
   */
  public Map<String, Object> signIn(String phone, String actor, HttpServletRequest req) {
    var u = db.queryForMap("""
        SELECT id,full_name,phone,email,role,preferred_language,registration_status,password_hash IS NOT NULL AS has_password
        FROM users WHERE phone=?
        """, phone);
    var t = tokens.issue(((Number) u.get("id")).longValue(), phone, (String) u.get("role"), actor, req.getHeader("User-Agent"));
    Map<String, Object> user = new HashMap<>(u);
    user.put("has_password", truthy(u.get("has_password")));
    user.put("actor", actor);
    Map<String, Object> out = new HashMap<>(t);
    out.put("user", user);
    out.put("needsCompletion", INCOMPLETE.equals(u.get("registration_status")));
    return out;
  }
}
