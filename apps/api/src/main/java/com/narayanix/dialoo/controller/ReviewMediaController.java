package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.media.FeatureMedia;
import com.narayanix.dialoo.media.FeatureMedia.Purpose;
import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.ForbiddenException;
import com.narayanix.dialoo.service.PermissionService;
import com.narayanix.dialoo.service.ReviewRatings;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.util.List;
import java.util.Map;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class ReviewMediaController {
  public record Edit(@Min(1) @Max(5) int rating, @Size(max=1000) String comment,
      boolean replaceMedia, @Size(max=5) List<String> drafts) {}
  public record Moderation(@NotBlank @Pattern(regexp="PUBLISHED|HIDDEN") String status) {}
  private final JdbcTemplate db;
  private final CurrentUser me;
  private final PermissionService permissions;
  private final AuditService audit;
  private final FeatureMedia media;

  public ReviewMediaController(JdbcTemplate db, CurrentUser me, PermissionService permissions,
      AuditService audit, FeatureMedia media) {
    this.db=db;
    this.me=me;
    this.permissions=permissions;
    this.audit=audit;
    this.media=media;
  }

  @GetMapping("/bookings/{bookingId}/my-review")
  public ResponseEntity<Map<String,Object>> mine(@PathVariable long bookingId, Authentication auth) {
    requireCustomer(auth);
    var rows=db.queryForList("""
        SELECT r.id,r.rating,r.comment,r.status,r.created_at,
          (r.created_at>=UTC_TIMESTAMP()-INTERVAL 30 DAY) AS editable
        FROM reviews r JOIN bookings b ON b.id=r.booking_id
        WHERE r.booking_id=? AND r.customer_id=? AND b.status='COMPLETED'
        """,bookingId,me.id(auth));
    if (rows.isEmpty()) return noStore(Map.of());
    var row=rows.getFirst();
    row.put("media", media.list(Purpose.REVIEW,id(row)));
    return noStore(row);
  }

  @PutMapping("/reviews/{id}")
  @Transactional
  public Map<String,Long> edit(@PathVariable long id,@Valid @RequestBody Edit input,Authentication auth) {
    requireCustomer(auth);
    long user=me.id(auth);
    var rows=db.queryForList("""
        SELECT r.provider_id FROM reviews r JOIN bookings b ON b.id=r.booking_id
        WHERE r.id=? AND r.customer_id=? AND b.status='COMPLETED'
          AND r.created_at>=UTC_TIMESTAMP()-INTERVAL 30 DAY
        """,Long.class,id,user);
    if (rows.isEmpty()) throw new ForbiddenException("This review cannot be edited.");
    long provider=rows.getFirst();
    ReviewRatings.lock(db,provider);
    db.queryForObject("SELECT id FROM reviews WHERE id=? AND customer_id=? FOR UPDATE",Long.class,id,user);
    db.update("UPDATE reviews SET rating=?,comment=? WHERE id=?",input.rating(),input.comment(),id);
    if (input.replaceMedia()) media.retireAll(Purpose.REVIEW,id);
    media.attach(user,Purpose.REVIEW,id,input.drafts()==null ? List.of() : input.drafts());
    ReviewRatings.recalculate(db,provider);
    return Map.of("id",id);
  }

  @GetMapping("/provider/reviews")
  public ResponseEntity<List<Map<String,Object>>> assigned(@RequestParam(defaultValue="0") int page, Authentication auth) {
    return noStore(withMedia(db.queryForList("""
        SELECT r.id,r.rating,r.comment,r.provider_response,r.created_at
        FROM reviews r JOIN providers p ON p.id=r.provider_id
        WHERE p.user_id=? AND r.status='PUBLISHED'
        ORDER BY r.id DESC LIMIT 25 OFFSET ?
        """,me.id(auth),offset(page))));
  }

  @GetMapping("/admin/reviews")
  public ResponseEntity<List<Map<String,Object>>> admin(@RequestParam(defaultValue="PUBLISHED") String status,
      @RequestParam(defaultValue="0") int page, Authentication auth) {
    permissions.require(auth,"CATALOG_MANAGE");
    return noStore(withMedia(db.queryForList("""
        SELECT r.id,r.rating,r.comment,r.status,r.created_at,r.provider_id,p.business_name
        FROM reviews r JOIN providers p ON p.id=r.provider_id
        WHERE r.status=? ORDER BY r.id DESC LIMIT 25 OFFSET ?
        """,status,offset(page))));
  }

  @PutMapping("/admin/reviews/{id}")
  @Transactional
  public Map<String,Long> moderate(@PathVariable long id,@Valid @RequestBody Moderation input,Authentication auth,
      HttpServletRequest request) {
    permissions.require(auth,"CATALOG_MANAGE");
    long provider=db.queryForObject("SELECT provider_id FROM reviews WHERE id=?",Long.class,id);
    ReviewRatings.lock(db,provider);
    db.update("UPDATE reviews SET status=? WHERE id=?",input.status(),id);
    ReviewRatings.recalculate(db,provider);
    audit.log(me.id(auth),"REVIEW_MODERATED","REVIEW",Long.toString(id),input.status(),request.getRemoteAddr());
    return Map.of("id",id);
  }

  private List<Map<String,Object>> withMedia(List<Map<String,Object>> rows) {
    var assets = media.listByParent(Purpose.REVIEW, rows.stream().map(ReviewMediaController::id).toList());
    for (var row:rows) row.put("media", assets.getOrDefault(id(row), List.of()));
    return rows;
  }

  private void requireCustomer(Authentication auth) {
    if (!"CUSTOMER".equals(me.actor(auth))) throw new ForbiddenException("Customer account required.");
  }

  private static long id(Map<String,Object> row) { return ((Number)row.get("id")).longValue(); }
  private static int offset(int page) { return Math.clamp(page,0,20000)*25; }
  private static <T> ResponseEntity<T> noStore(T body) {
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(body);
  }
}
