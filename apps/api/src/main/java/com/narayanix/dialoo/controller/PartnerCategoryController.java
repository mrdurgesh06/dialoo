package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.PartnerOffers;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Size;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/**
 * The categories a Dialoo Partner works in. A partner picks them from the Admin's master catalogue; the primary
 * category is also kept in providers.category_id, which older app versions read.
 */
@RestController @RequestMapping("/api/v1")
public class PartnerCategoryController {
  public record Choice(@NotEmpty @Size(max = PartnerOffers.MAX_CATEGORIES) List<Long> categoryIds, Long primaryCategoryId) {}

  private final JdbcTemplate db; private final CurrentUser me; private final AuditService audit;
  public PartnerCategoryController(JdbcTemplate db, CurrentUser me, AuditService audit) { this.db = db; this.me = me; this.audit = audit; }

  /** Every active category, marked with whether the partner works in it and how many of its services they list. */
  @GetMapping("/provider/categories")
  public List<Map<String, Object>> list(Authentication a) {
    long provider = providerId(a);
    return db.queryForList("""
      SELECT c.id,c.name,c.name_hi,c.slug,c.icon,
             (pc.status='ACTIVE') AS selected, COALESCE(pc.is_primary,FALSE) AS is_primary,
             (SELECT COUNT(*) FROM services s WHERE s.category_id=c.id AND s.is_active=TRUE) AS service_count,
             (SELECT COUNT(*) FROM provider_services ps JOIN services s ON s.id=ps.service_id WHERE ps.provider_id=? AND s.category_id=c.id) AS listed_services
      FROM categories c LEFT JOIN provider_categories pc ON pc.category_id=c.id AND pc.provider_id=?
      WHERE c.active=TRUE ORDER BY (pc.status='ACTIVE') DESC, c.display_order, c.name
      """, provider, provider);
  }

  /**
   * Replaces the partner's categories. A category left out is switched off, not deleted: its services stop being
   * bookable but the partner's prices are kept if they add it back. Bookings already made are not changed.
   */
  @PutMapping("/provider/categories")
  @Transactional
  public Map<String, Object> choose(@Valid @RequestBody Choice r, Authentication a) {
    long provider = providerId(a);
    var chosen = new LinkedHashSet<Long>();
    for (Long id : r.categoryIds()) if (id != null) chosen.add(id);
    if (chosen.isEmpty()) throw new IllegalArgumentException("Choose at least one category.");
    if (chosen.size() > PartnerOffers.MAX_CATEGORIES) throw new IllegalArgumentException("Choose at most 10 categories.");
    for (Long id : chosen) {
      if (db.queryForList("SELECT id FROM categories WHERE id=? AND active=TRUE", Long.class, id).isEmpty()) throw new IllegalArgumentException("Choose a valid category");
    }
    Long current = db.queryForObject("SELECT category_id FROM providers WHERE id=? FOR UPDATE", Long.class, provider);
    long primary = r.primaryCategoryId() != null ? r.primaryCategoryId() : chosen.contains(current) ? current : chosen.getFirst();
    if (!chosen.contains(primary)) throw new IllegalArgumentException("The main category must be one of the chosen categories.");
    db.update("UPDATE provider_categories SET status='INACTIVE', is_primary=FALSE WHERE provider_id=?", provider);
    for (Long id : chosen) {
      db.update("""
        INSERT INTO provider_categories(provider_id,category_id,is_primary,status,source) VALUES(?,?,?,'ACTIVE','PARTNER')
        ON DUPLICATE KEY UPDATE status='ACTIVE', is_primary=VALUES(is_primary)
        """, provider, id, id == primary);
    }
    db.update("UPDATE providers SET category_id=? WHERE id=?", primary, provider);
    audit.log(me.id(a), "PARTNER_CATEGORIES_UPDATED", "PROVIDER", String.valueOf(provider), "categories=" + chosen + " primary=" + primary, null);
    return Map.of("categoryIds", List.copyOf(chosen), "primaryCategoryId", primary);
  }

  private long providerId(Authentication a) {
    var ids = db.queryForList("SELECT id FROM providers WHERE user_id=? AND deleted_at IS NULL", Long.class, me.id(a));
    if (ids.isEmpty()) throw new IllegalArgumentException("No provider application exists for this account");
    return ids.getFirst();
  }
}
