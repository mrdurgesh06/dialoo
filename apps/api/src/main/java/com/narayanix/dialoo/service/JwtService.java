package com.narayanix.dialoo.service;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Date;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import javax.crypto.SecretKey;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

@Service
public class JwtService {
  private final SecretKey key;
  private final long expiryMinutes;

  public JwtService(@Value("${app.jwt.secret}") String secret, @Value("${app.jwt.expiration-minutes}") long expiryMinutes) {
    if (secret.getBytes(StandardCharsets.UTF_8).length < 32) throw new IllegalArgumentException("JWT_SECRET must be at least 32 bytes");
    this.key = Keys.hmacShaKeyFor(secret.getBytes(StandardCharsets.UTF_8));
    this.expiryMinutes = expiryMinutes;
  }

  /** Consumer / partner access token. `actor` (CUSTOMER or PROVIDER) is the side the person chose at login; it never changes for the life of the session. */
  public String create(String phone, String role, String actor) {
    Instant now = Instant.now();
    return Jwts.builder().subject(phone).claim("role", role).claim("actor", actor).issuedAt(Date.from(now))
      .expiration(Date.from(now.plusSeconds(expiryMinutes * 60))).signWith(key).compact();
  }

  public String createBound(String phone,String role,String actor,long user,long phoneEpoch) {
    Instant now=Instant.now();
    return Jwts.builder().subject(phone).claim("role",role).claim("actor",actor)
        .claim("uid",user).claim("phone_epoch",phoneEpoch).issuedAt(Date.from(now))
        .expiration(Date.from(now.plusSeconds(expiryMinutes*60))).signWith(key).compact();
  }

  public static boolean matchesPhoneAccount(Claims claims,Map<String,Object> row,JdbcTemplate db) {
    Object user=claims.get("uid");
    Object epoch=claims.get("phone_epoch");
    if (user!=null || epoch!=null) {
      return user instanceof Number uid && epoch instanceof Number ver
          && uid.longValue()==((Number)row.get("id")).longValue()
          && ver.longValue()==((Number)row.get("phone_epoch")).longValue();
    }
    if (claims.get("sid") instanceof String sid) {
      return !db.queryForList("""
          SELECT id FROM admin_sessions WHERE id=? AND user_id=? AND revoked_at IS NULL
          AND expires_at>UTC_TIMESTAMP()
          """,String.class,sid,row.get("id")).isEmpty();
    }
    String normalized;
    try { normalized=OtpService.normalize(claims.getSubject()); }
    catch (IllegalArgumentException legacy) { return true; }
    return db.queryForList("SELECT mobile FROM mobile_token_fences WHERE mobile=?",String.class,normalized).isEmpty();
  }

  /** Admin access token. Bound to a server-side admin_sessions row (sid) so it can be revoked at any time. */
  public String createAdmin(String phone, String role, String sessionId, long minutes) {
    Instant now = Instant.now();
    return Jwts.builder().subject(phone).claim("role", role).claim("sid", sessionId).claim("amr", "pwd+otp")
      .issuedAt(Date.from(now)).expiration(Date.from(now.plusSeconds(minutes * 60))).signWith(key).compact();
  }

  /** Short-lived step proof (typ = mfa | pwreset | pwchange). It is NOT an access token and cannot call any API. */
  public String createChallenge(String subject, String type, long seconds) {
    Instant now = Instant.now();
    return Jwts.builder().subject(subject).id(java.util.UUID.randomUUID().toString()).claim("typ", type).issuedAt(Date.from(now))
      .expiration(Date.from(now.plusSeconds(seconds))).signWith(key).compact();
  }

  public String createMfaChallenge(String phone, long seconds) { return createChallenge(phone, "mfa", seconds); }

  public Claims parse(String token) {
    return Jwts.parser().verifyWith(key).build().parseSignedClaims(token).getPayload();
  }
}
