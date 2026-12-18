package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.media.FeatureMedia;
import com.narayanix.dialoo.media.FeatureMedia.Purpose;
import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.PermissionService;
import com.narayanix.dialoo.service.Sql;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import jakarta.servlet.http.HttpServletRequest;
import java.time.LocalDate;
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
public class PortfolioController {
  public record Work(@NotBlank @Size(max=160) String title, @NotBlank @Size(max=2000) String description,
      @Positive long categoryId, @NotNull @PastOrPresent LocalDate completedOn, int displayOrder,
      boolean visible, boolean replaceMedia, @Size(max=7) List<String> drafts) {}
  public record Decision(@NotBlank @Pattern(regexp="APPROVED|REJECTED") String moderation) {}
  private final JdbcTemplate db;
  private final Sql sql;
  private final CurrentUser me;
  private final PermissionService permissions;
  private final FeatureMedia media;
  private final AuditService audit;

  public PortfolioController(JdbcTemplate db, Sql sql, CurrentUser me, PermissionService permissions,
      FeatureMedia media, AuditService audit) {
    this.db = db;
    this.sql = sql;
    this.me = me;
    this.permissions = permissions;
    this.media = media;
    this.audit = audit;
  }

  @GetMapping("/providers/{providerId}/portfolio")
  public ResponseEntity<List<Map<String,Object>>> publicList(@PathVariable long providerId) {
    return response(withMedia(db.queryForList("""
        SELECT w.id,w.title,w.description,w.completed_on,w.category_id,c.name AS category,c.name_hi AS category_hi
        FROM partner_portfolio w JOIN v_provider_search p ON p.id=w.provider_id
        JOIN categories c ON c.id=w.category_id
        WHERE w.provider_id=? AND w.visible=TRUE AND w.moderation='APPROVED'
        ORDER BY w.display_order,w.id LIMIT 30
        """, providerId)));
  }

  @GetMapping("/provider/portfolio")
  public ResponseEntity<List<Map<String,Object>>> mine(Authentication auth) {
    return response(withMedia(db.queryForList("""
        SELECT w.* FROM partner_portfolio w JOIN providers p ON p.id=w.provider_id
        WHERE p.user_id=? ORDER BY w.display_order,w.id LIMIT 30
        """, me.id(auth))));
  }

  @PostMapping("/provider/portfolio")
  @Transactional
  public Map<String,Long> create(@Valid @RequestBody Work work, Authentication auth) {
    long user = me.id(auth);
    long provider = db.queryForObject("SELECT id FROM providers WHERE user_id=? FOR UPDATE", Long.class, user);
    Integer count = db.queryForObject("SELECT COUNT(*) FROM partner_portfolio WHERE provider_id=?", Integer.class, provider);
    if (count != null && count >= 30) throw new IllegalArgumentException("Portfolio limit reached.");
    validateCategory(work.categoryId());
    long id = sql.insert("""
        INSERT INTO partner_portfolio(provider_id,category_id,title,description,completed_on,display_order,visible)
        VALUES(?,?,?,?,?,?,?)
        """, provider, work.categoryId(), work.title().strip(), work.description().strip(),
        work.completedOn(), work.displayOrder(), work.visible());
    media.attach(user, Purpose.PORTFOLIO, id, drafts(work));
    return Map.of("id",id);
  }

  @PutMapping("/provider/portfolio/{id}")
  @Transactional
  public Map<String,Long> update(@PathVariable long id, @Valid @RequestBody Work work, Authentication auth) {
    long user = me.id(auth);
    own(id, user);
    validateCategory(work.categoryId());
    db.update("""
        UPDATE partner_portfolio SET category_id=?,title=?,description=?,completed_on=?,
          display_order=?,visible=?,moderation='PENDING' WHERE id=?
        """, work.categoryId(), work.title().strip(), work.description().strip(), work.completedOn(),
        work.displayOrder(), work.visible(), id);
    if (work.replaceMedia()) media.retireAll(Purpose.PORTFOLIO, id);
    media.attach(user, Purpose.PORTFOLIO, id, drafts(work));
    return Map.of("id",id);
  }

  @DeleteMapping("/provider/portfolio/{id}")
  @Transactional
  public Map<String,Long> delete(@PathVariable long id, Authentication auth) {
    own(id, me.id(auth));
    media.retireAll(Purpose.PORTFOLIO,id);
    db.update("DELETE FROM partner_portfolio WHERE id=?",id);
    return Map.of("id",id);
  }

  @GetMapping("/admin/portfolio")
  public ResponseEntity<List<Map<String,Object>>> adminList(@RequestParam(defaultValue="PENDING") String moderation,
      @RequestParam(defaultValue="0") int page, Authentication auth) {
    permissions.require(auth,"CATALOG_MANAGE");
    return response(withMedia(db.queryForList("""
        SELECT w.*,p.business_name FROM partner_portfolio w JOIN providers p ON p.id=w.provider_id
        WHERE w.moderation=? ORDER BY w.id DESC LIMIT 25 OFFSET ?
        """, moderation, Math.clamp(page, 0, 20000) * 25)));
  }

  @PutMapping("/admin/portfolio/{id}")
  @Transactional
  public Map<String,Long> moderate(@PathVariable long id, @Valid @RequestBody Decision decision,
      Authentication auth, HttpServletRequest request) {
    permissions.require(auth,"CATALOG_MANAGE");
    if (db.update("UPDATE partner_portfolio SET moderation=? WHERE id=?",decision.moderation(),id) == 0) {
      throw new IllegalArgumentException("Portfolio item not found.");
    }
    audit.log(me.id(auth),"PORTFOLIO_MODERATED","PORTFOLIO",Long.toString(id),decision.moderation(),request.getRemoteAddr());
    return Map.of("id",id);
  }

  private void own(long id,long user) {
    var rows = db.queryForList("""
        SELECT w.id FROM partner_portfolio w JOIN providers p ON p.id=w.provider_id
        WHERE w.id=? AND p.user_id=? FOR UPDATE
        """,Long.class,id,user);
    if (rows.isEmpty()) throw new com.narayanix.dialoo.service.ForbiddenException("Portfolio item is unavailable.");
  }

  private void validateCategory(long category) {
    if (db.queryForList("SELECT id FROM categories WHERE id=? AND active=TRUE", Long.class, category).isEmpty()) {
      throw new IllegalArgumentException("Choose an active category.");
    }
  }

  private List<Map<String,Object>> withMedia(List<Map<String,Object>> rows) {
    var assets = media.listByParent(Purpose.PORTFOLIO, rows.stream()
        .map(row -> ((Number) row.get("id")).longValue()).toList());
    for (var row : rows) row.put("media", assets.getOrDefault(((Number) row.get("id")).longValue(), List.of()));
    return rows;
  }

  private static List<String> drafts(Work work) {
    return work.drafts() == null ? List.of() : work.drafts();
  }

  private static <T> ResponseEntity<T> response(T data) {
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(data);
  }
}
