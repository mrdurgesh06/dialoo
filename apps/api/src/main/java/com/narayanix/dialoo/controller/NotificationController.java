package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.media.ProfileMediaService;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

/** Notification feed (SRS 10.13) + public platform reads (plans, feature flags). */
@RestController @RequestMapping("/api/v1")
public class NotificationController {
  private final JdbcTemplate db; private final CurrentUser me;
  private final ProfileMediaService profiles;
  public NotificationController(JdbcTemplate db, CurrentUser me, ProfileMediaService profiles) { this.db = db; this.me = me; this.profiles = profiles; }

  @GetMapping("/subscription-plans") public List<Map<String, Object>> plans() {
    return db.queryForList("SELECT id,name,name_hi,price,billing_period,features,features_hi,request_limit FROM subscription_plans WHERE active=TRUE ORDER BY price");
  }

  @GetMapping("/feature-flags") public Map<String, Boolean> flags() {
    Map<String, Boolean> m = new LinkedHashMap<>();
    db.queryForList("SELECT flag_key,is_enabled FROM feature_flags ORDER BY flag_key").forEach(r -> m.put((String) r.get("flag_key"), Boolean.TRUE.equals(r.get("is_enabled"))));
    return m;
  }

  /** A consumer session sees USER + BROADCAST notifications, a partner session sees PROVIDER + BROADCAST ones; staff see everything addressed to them. */
  private String audienceFilter(Authentication a) {
    if (me.isStaff(a)) return "";
    return "PROVIDER".equals(me.actor(a)) ? " AND audience IN ('PROVIDER','BROADCAST')" : " AND audience IN ('USER','BROADCAST')";
  }

  @GetMapping("/notifications") public Map<String, Object> list(@RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "20") int size, @RequestParam(defaultValue = "false") boolean unreadOnly, Authentication a) {
    long uid = me.id(a); int s = Math.min(Math.max(size, 1), 50), p = Math.max(page, 0); String aud = audienceFilter(a);
    var items = db.queryForList("""
        SELECT n.id,n.type,n.title,n.body,n.entity_type,n.entity_id,n.audience,n.priority,n.read_at,n.created_at,
               partner.id AS partner_id,partner.avatar_index
        FROM notifications n
        LEFT JOIN bookings b ON n.entity_type='BOOKING' AND b.id=n.entity_id
          AND b.customer_id=n.user_id AND n.audience='USER' AND ?
        LEFT JOIN v_provider_search partner ON partner.id=b.provider_id
        WHERE n.user_id=?
        """ + aud + (unreadOnly ? " AND n.read_at IS NULL" : "") + " ORDER BY n.id DESC LIMIT ? OFFSET ?",
        "CUSTOMER".equals(me.actor(a)), uid, s, (long) p * s);
    profiles.addPartnerArtwork(items,"partner_id","photo_url");
    Long unread = db.queryForObject("SELECT COUNT(*) FROM notifications WHERE user_id=? AND read_at IS NULL" + aud, Long.class, uid);
    return Map.of("items", items, "unread", unread == null ? 0 : unread, "page", p, "size", s);
  }

  @GetMapping("/notifications/{id}") public Map<String,Object> detail(@PathVariable long id, Authentication a) {
    var rows = db.queryForList("""
        SELECT id,title,body,entity_type,entity_id
        FROM notifications WHERE id=? AND user_id=?
        """ + audienceFilter(a), id, me.id(a));
    if (rows.isEmpty()) throw new com.narayanix.dialoo.service.ForbiddenException("Notification unavailable.");
    return rows.getFirst();
  }

  @GetMapping("/notifications/unread-count") public Map<String, Object> unread(Authentication a) {
    String aud = audienceFilter(a);
    long uid = me.id(a);
    // One statement keeps both values in the same consistent read snapshot.
    var counts = db.queryForMap(
        "SELECT (SELECT COUNT(*) FROM notifications WHERE user_id=? AND read_at IS NULL" + aud
        + ") AS unread, COALESCE((SELECT id FROM notifications WHERE user_id=?" + aud
        + " ORDER BY id DESC LIMIT 1),0) AS latestId", uid, uid);
    return Map.of("unread", ((Number) counts.get("unread")).longValue(), "latestId", ((Number) counts.get("latestId")).longValue());
  }

  @PatchMapping("/notifications/{id}/read") public Map<String, Object> markRead(@PathVariable long id, Authentication a) {
    db.update("UPDATE notifications SET read_at=UTC_TIMESTAMP() WHERE id=? AND user_id=? AND read_at IS NULL" + audienceFilter(a), id, me.id(a));
    return Map.of("id", id, "read", true);
  }

  @PostMapping("/notifications/read-all") public Map<String, Object> readAll(Authentication a) {
    int n = db.update("UPDATE notifications SET read_at=UTC_TIMESTAMP() WHERE user_id=? AND read_at IS NULL" + audienceFilter(a), me.id(a));
    return Map.of("updated", n);
  }
}
