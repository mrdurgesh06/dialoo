package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.CurrentUser;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.Map;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

/** Push-token registry (multi-device). Identity always comes from the JWT. */
@RestController @RequestMapping("/api/v1")
public class DeviceController {
  public record TokenReq(@NotBlank @Size(max = 255) String token, @Pattern(regexp = "(?i)ANDROID|IOS|WEB") String platform, @Pattern(regexp = "(?i)en|hi") String language) {}
  public record TokenRemove(@NotBlank @Size(max = 255) String token) {}

  public record InstallationOperation(
      @NotBlank @Pattern(regexp = "[A-Za-z0-9_-]{43}") String installation,
      @jakarta.validation.constraints.Positive long revision,
      @Size(max = 255) @Pattern(regexp = "\\S+") String token,
      @Pattern(regexp = "ANDROID|IOS") String platform,
      @Pattern(regexp = "en|hi") String language) {}

  private final JdbcTemplate db; private final CurrentUser me;
  public DeviceController(JdbcTemplate db, CurrentUser me) { this.db = db; this.me = me; }

  /** Idempotent. A token that moves to another account (shared phone, re-login) is re-assigned, never duplicated. Safe to call after every login / token refresh. */
  @PostMapping("/devices/push-token") public Map<String, Object> register(@Valid @RequestBody TokenReq r, Authentication a) {
    long uid = me.id(a); String actor = me.actor(a);
    String platform = r.platform() == null ? "ANDROID" : r.platform().toUpperCase();
    String lang = r.language() == null ? null : r.language().toLowerCase();
    db.update("INSERT INTO device_tokens(user_id,token,platform,actor,language,last_seen_at) VALUES(?,?,?,?,?,UTC_TIMESTAMP()) " +
      "ON DUPLICATE KEY UPDATE user_id=IF(installation_hash IS NULL,VALUES(user_id),user_id), " +
      "platform=IF(installation_hash IS NULL,VALUES(platform),platform), actor=IF(installation_hash IS NULL,VALUES(actor),actor), " +
      "language=IF(installation_hash IS NULL,COALESCE(VALUES(language),language),language), " +
      "last_seen_at=IF(installation_hash IS NULL,UTC_TIMESTAMP(),last_seen_at), disabled_at=IF(installation_hash IS NULL,NULL,disabled_at)",
      uid, r.token(), platform, actor, lang);
    return Map.of("registered", true);
  }

  /** Called on logout: only the caller's own token row is touched. */
  @PostMapping("/devices/push-token/remove") public Map<String, Object> remove(@Valid @RequestBody TokenRemove r, Authentication a) {
    int n = db.update("DELETE FROM device_tokens WHERE token=? AND user_id=? AND actor=? AND installation_hash IS NULL", r.token(), me.id(a), me.actor(a));
    return Map.of("removed", n > 0);
  }

  /** Installation proof is an opaque random capability. Account and actor are resolved from authentication. */
  @PostMapping("/devices/push-installation")
  @Transactional
  public Map<String, Object> updateInstallation(@Valid @RequestBody InstallationOperation operation, Authentication authentication) {
    byte[] installation = installationHash(operation.installation());
    long user = me.id(authentication);
    String actor = me.actor(authentication);
    String token = operation.token();
    if (token != null && operation.platform() == null) {
      throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Device platform required.");
    }
    db.update("""
        INSERT INTO push_installations(installation_hash) VALUES(?)
        ON DUPLICATE KEY UPDATE installation_hash=installation_hash
        """, installation);
    var state = db.queryForMap("""
        SELECT operation_revision,user_id,actor,active_token
        FROM push_installations WHERE installation_hash=? FOR UPDATE
        """, installation);
    long current = ((Number) state.get("operation_revision")).longValue();
    boolean sameOwner = state.get("user_id") instanceof Number owner &&
        owner.longValue() == user && actor.equals(state.get("actor"));
    String previous = (String) state.get("active_token");
    if (operation.revision() < current) throw stale();
    if (operation.revision() == current) {
      if (sameOwner && java.util.Objects.equals(previous, token)) return Map.of("applied", true);
      throw stale();
    }
    if (token != null) {
      db.update("""
          INSERT INTO device_tokens(user_id,token,platform,actor,language,last_seen_at,installation_hash)
          VALUES(?,?,?,?,?,UTC_TIMESTAMP(),?) ON DUPLICATE KEY UPDATE token=token
          """, user, token, operation.platform(), actor, operation.language(), installation);
      int claimed = db.update("""
          UPDATE device_tokens SET user_id=?,platform=?,actor=?,language=?,last_seen_at=UTC_TIMESTAMP(),
            disabled_at=NULL,installation_hash=? WHERE token=? AND (installation_hash IS NULL OR installation_hash=?)
          """, user, operation.platform(), actor, operation.language(), installation, token, installation);
      if (claimed != 1 && db.queryForList("SELECT id FROM device_tokens WHERE token=? AND installation_hash=?",
          token, installation).isEmpty()) throw stale();
    }
    if (previous != null && !previous.equals(token)) {
      db.update("UPDATE device_tokens SET disabled_at=UTC_TIMESTAMP() WHERE token=? AND installation_hash=?",
          previous, installation);
    }
    db.update("""
        UPDATE push_installations SET operation_revision=?,user_id=?,actor=?,active_token=?
        WHERE installation_hash=?
        """, operation.revision(), user, actor, token, installation);
    return Map.of("applied", true);
  }

  private static byte[] installationHash(String value) {
    try {
      return MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.US_ASCII));
    } catch (java.security.NoSuchAlgorithmException impossible) {
      throw new IllegalStateException(impossible);
    }
  }

  private static ResponseStatusException stale() {
    return new ResponseStatusException(HttpStatus.CONFLICT, "Device association changed.");
  }
}
