package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.CurrentUser;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

/** Push-token registry (multi-device). Identity always comes from the JWT. */
@RestController @RequestMapping("/api/v1")
public class DeviceController {
  public record TokenReq(@NotBlank @Size(max = 255) String token, @Pattern(regexp = "(?i)ANDROID|IOS|WEB") String platform, @Pattern(regexp = "(?i)en|hi") String language) {}
  public record TokenRemove(@NotBlank @Size(max = 255) String token) {}

  private final JdbcTemplate db; private final CurrentUser me;
  public DeviceController(JdbcTemplate db, CurrentUser me) { this.db = db; this.me = me; }

  /** Idempotent. A token that moves to another account (shared phone, re-login) is re-assigned, never duplicated. Safe to call after every login / token refresh. */
  @PostMapping("/devices/push-token") public Map<String, Object> register(@Valid @RequestBody TokenReq r, Authentication a) {
    long uid = me.id(a); String actor = me.actor(a);
    String platform = r.platform() == null ? "ANDROID" : r.platform().toUpperCase();
    String lang = r.language() == null ? null : r.language().toLowerCase();
    db.update("INSERT INTO device_tokens(user_id,token,platform,actor,language,last_seen_at) VALUES(?,?,?,?,?,UTC_TIMESTAMP()) " +
      "ON DUPLICATE KEY UPDATE user_id=VALUES(user_id), platform=VALUES(platform), actor=VALUES(actor), language=COALESCE(VALUES(language),language), last_seen_at=UTC_TIMESTAMP(), disabled_at=NULL",
      uid, r.token(), platform, actor, lang);
    return Map.of("registered", true);
  }

  /** Called on logout: only the caller's own token row is touched. */
  @PostMapping("/devices/push-token/remove") public Map<String, Object> remove(@Valid @RequestBody TokenRemove r, Authentication a) {
    int n = db.update("DELETE FROM device_tokens WHERE token=? AND user_id=?", r.token(), me.id(a));
    return Map.of("removed", n > 0);
  }
}
