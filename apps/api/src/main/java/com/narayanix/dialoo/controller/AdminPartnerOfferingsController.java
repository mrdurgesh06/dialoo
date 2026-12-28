package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.NotificationService;
import com.narayanix.dialoo.service.PermissionService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/**
 * Admin view of what each Dialoo Partner offers: their categories, their offers, qualification review and
 * pricing monitoring. The Admin enforces policy (categories, qualifications, availability) but never sets a
 * partner's selling price.
 */
@RestController @RequestMapping("/api/v1/admin")
public class AdminPartnerOfferingsController {
  public record CategoryStatus(@NotNull @Pattern(regexp = "ACTIVE|INACTIVE") String status, @Size(max = 300) String note) {}
  public record OfferReview(@Pattern(regexp = "PENDING|VERIFIED|REJECTED|NOT_REQUIRED") String qualificationStatus,
      @Size(max = 300) String note, Boolean available) {}

  private final JdbcTemplate db; private final CurrentUser me; private final PermissionService perm;
  private final AuditService audit; private final NotificationService notify;
  public AdminPartnerOfferingsController(JdbcTemplate db, CurrentUser me, PermissionService perm, AuditService audit, NotificationService notify) {
    this.db = db; this.me = me; this.perm = perm; this.audit = audit; this.notify = notify;
  }

  static final String OFFER_COLUMNS = """
      ps.provider_id, ps.service_id, s.name AS service_name, s.name_hi AS service_name_hi, c.id AS category_id, c.name AS category,
      s.pricing_type, s.unit_label, ps.price, ps.offer_enabled, ps.available,
      COALESCE(ps.pricing_model, CASE s.pricing_type WHEN 'HOURLY' THEN 'PER_HOUR' WHEN 'UNIT_BASED' THEN 'PER_UNIT' WHEN 'INSPECTION_QUOTE' THEN 'INSPECTION' ELSE 'FIXED' END) AS pricing_model,
      ps.visit_charge, ps.duration_minutes, ps.materials_included, ps.notes, ps.experience_years,
      ps.qualification_status, ps.qualification_note, ps.qualification_reviewed_at, s.requires_qualification,
      s.min_partner_price, s.max_partner_price, s.recommended_partner_price, ps.pricing_version, ps.updated_at,
      ((s.min_partner_price IS NOT NULL AND ps.price < s.min_partner_price) OR (s.max_partner_price IS NOT NULL AND ps.price > s.max_partner_price)) AS out_of_range,
      (b.service_id IS NOT NULL) AS bookable,
      (pc.status='ACTIVE') AS category_active
      """;
  static final String OFFER_FROM = """
      FROM provider_services ps JOIN services s ON s.id=ps.service_id JOIN categories c ON c.id=s.category_id
      JOIN providers p ON p.id=ps.provider_id
      LEFT JOIN provider_categories pc ON pc.provider_id=ps.provider_id AND pc.category_id=s.category_id
      LEFT JOIN v_bookable_service_offers b ON b.provider_id=ps.provider_id AND b.service_id=ps.service_id
      """;

  /** One partner's categories and offers. */
  @GetMapping("/providers/{id}/offerings")
  public Map<String, Object> offerings(@PathVariable long id, Authentication a) {
    perm.require(a, "PROVIDER_VIEW");
    if (db.queryForList("SELECT id FROM providers WHERE id=?", Long.class, id).isEmpty()) throw new IllegalArgumentException("Provider not found");
    var out = new LinkedHashMap<String, Object>();
    out.put("categories", db.queryForList("""
      SELECT c.id,c.name,c.name_hi,c.icon,pc.is_primary,pc.status,pc.source,pc.created_at,
             (SELECT COUNT(*) FROM provider_services ps JOIN services s ON s.id=ps.service_id WHERE ps.provider_id=pc.provider_id AND s.category_id=c.id) AS offers
      FROM provider_categories pc JOIN categories c ON c.id=pc.category_id WHERE pc.provider_id=?
      ORDER BY pc.is_primary DESC, pc.status, c.display_order, c.name
      """, id));
    out.put("offerings", db.queryForList("SELECT " + OFFER_COLUMNS + OFFER_FROM + " WHERE ps.provider_id=? ORDER BY c.display_order, c.name, s.name", id));
    return out;
  }

  /** Switches one of a partner's categories on or off. The primary category cannot be switched off here. */
  @PatchMapping("/providers/{id}/categories/{categoryId}")
  @Transactional
  public Map<String, Object> categoryStatus(@PathVariable long id, @PathVariable long categoryId, @Valid @RequestBody CategoryStatus r,
      Authentication a, HttpServletRequest req) {
    perm.require(a, "PROVIDER_APPROVE");
    var rows = db.queryForList("SELECT is_primary FROM provider_categories WHERE provider_id=? AND category_id=? FOR UPDATE", id, categoryId);
    if (rows.isEmpty()) throw new IllegalArgumentException("This partner does not work in this category.");
    if ("INACTIVE".equals(r.status()) && Boolean.TRUE.equals(rows.getFirst().get("is_primary"))) {
      throw new IllegalArgumentException("The partner's main category cannot be switched off.");
    }
    db.update("UPDATE provider_categories SET status=?, source=IF(source='LEGACY_OFFER','ADMIN',source) WHERE provider_id=? AND category_id=?", r.status(), id, categoryId);
    audit.log(me.id(a), "PARTNER_CATEGORY_" + r.status(), "PROVIDER", String.valueOf(id), "category=" + categoryId + (r.note() == null ? "" : " note=" + r.note()), req.getRemoteAddr());
    Long user = partnerUser(id);
    String category = db.queryForObject("SELECT name FROM categories WHERE id=?", String.class, categoryId);
    if ("INACTIVE".equals(r.status())) notify.toUser(user, "PARTNER_CATEGORY_CHANGED", "Category paused",
        "Dialoo paused your services in " + category + "." + (blank(r.note()) ? "" : " " + r.note().strip()), "PROVIDER", id, "PROVIDER", "HIGH");
    return Map.of("providerId", id, "categoryId", categoryId, "status", r.status());
  }

  /** Records the qualification decision for one offer and/or pauses it. The partner's price is never changed. */
  @PatchMapping("/providers/{id}/offerings/{serviceId}")
  @Transactional
  public Map<String, Object> reviewOffer(@PathVariable long id, @PathVariable long serviceId, @Valid @RequestBody OfferReview r,
      Authentication a, HttpServletRequest req) {
    perm.require(a, "PROVIDER_APPROVE");
    if (r.qualificationStatus() == null && r.available() == null) throw new IllegalArgumentException("Nothing to change.");
    if ("REJECTED".equals(r.qualificationStatus()) && blank(r.note())) throw new IllegalArgumentException("Give a reason the partner can act on.");
    var rows = db.queryForList("SELECT s.name FROM provider_services ps JOIN services s ON s.id=ps.service_id WHERE ps.provider_id=? AND ps.service_id=? FOR UPDATE", id, serviceId);
    if (rows.isEmpty()) throw new IllegalArgumentException("This partner does not offer this service.");
    long admin = me.id(a);
    if (r.qualificationStatus() != null) {
      db.update("""
        UPDATE provider_services SET qualification_status=?, qualification_note=NULLIF(?,''), qualification_reviewed_by=?, qualification_reviewed_at=UTC_TIMESTAMP()
        WHERE provider_id=? AND service_id=?
        """, r.qualificationStatus(), r.note() == null ? null : r.note().strip(), admin, id, serviceId);
    }
    // Availability moves the offer version, so a checkout quote made before the pause is refused.
    if (r.available() != null) db.update("""
        UPDATE provider_services SET pricing_version=pricing_version+IF(available<=>?,0,1), available=? WHERE provider_id=? AND service_id=?
        """, r.available(), r.available(), id, serviceId);
    audit.log(admin, "PARTNER_OFFER_REVIEWED", "PROVIDER", String.valueOf(id),
        "service=" + serviceId + " qualification=" + r.qualificationStatus() + " available=" + r.available(), req.getRemoteAddr());
    String service = (String) rows.getFirst().get("name");
    Long user = partnerUser(id);
    if ("VERIFIED".equals(r.qualificationStatus())) notify.toUser(user, "PARTNER_QUALIFICATION", "Qualification verified",
        "You are verified for " + service + ". Customers can now book it if it is switched on.", "PROVIDER", id, "PROVIDER", "NORMAL");
    if ("REJECTED".equals(r.qualificationStatus())) notify.toUser(user, "PARTNER_QUALIFICATION", "Qualification not accepted",
        "Your qualification for " + service + " was not accepted: " + r.note().strip(), "PROVIDER", id, "PROVIDER", "HIGH");
    if (Boolean.FALSE.equals(r.available())) notify.toUser(user, "PARTNER_OFFER_PAUSED", "Service paused",
        "Dialoo paused " + service + " on your profile." + (blank(r.note()) ? "" : " " + r.note().strip()), "PROVIDER", id, "PROVIDER", "HIGH");
    return Map.of("providerId", id, "serviceId", serviceId, "bookable",
        !db.queryForList("SELECT 1 FROM v_bookable_service_offers WHERE provider_id=? AND service_id=?", id, serviceId).isEmpty());
  }

  /**
   * Pricing monitoring: per service, how many partners offer it, how many are bookable, the spread of partner
   * prices against the Admin's reference range, and how many offers need attention.
   */
  @GetMapping("/pricing-monitor")
  public List<Map<String, Object>> pricingMonitor(@RequestParam(required = false) Long categoryId, Authentication a) {
    perm.require(a, "PROVIDER_VIEW");
    return db.queryForList("""
      SELECT s.id, s.name, s.name_hi, c.id AS category_id, c.name AS category, s.pricing_type, s.unit_label, s.is_active,
             s.min_partner_price, s.recommended_partner_price, s.max_partner_price, s.requires_qualification,
             COUNT(ps.provider_id) AS offers,
             SUM(ps.offer_enabled AND ps.available) AS enabled_offers,
             COUNT(b.provider_id) AS bookable_offers,
             MIN(IF(ps.offer_enabled, ps.price, NULL)) AS min_price,
             ROUND(AVG(IF(ps.offer_enabled, ps.price, NULL)),2) AS avg_price,
             MAX(IF(ps.offer_enabled, ps.price, NULL)) AS max_price,
             SUM(ps.offer_enabled AND ((s.min_partner_price IS NOT NULL AND ps.price < s.min_partner_price) OR (s.max_partner_price IS NOT NULL AND ps.price > s.max_partner_price))) AS out_of_range,
             SUM(s.requires_qualification AND ps.qualification_status='PENDING') AS pending_qualifications
      FROM services s JOIN categories c ON c.id=s.category_id
      LEFT JOIN provider_services ps ON ps.service_id=s.id
      LEFT JOIN v_bookable_service_offers b ON b.provider_id=ps.provider_id AND b.service_id=ps.service_id
      WHERE (? IS NULL OR c.id=?)
      GROUP BY s.id ORDER BY c.display_order, c.name, s.name
      """, categoryId, categoryId);
  }

  /** Offers across all partners, filtered for review: pending qualifications, prices outside the range, or not bookable. */
  @GetMapping("/partner-offerings")
  public Map<String, Object> partnerOfferings(@RequestParam(required = false) Long serviceId, @RequestParam(required = false) Long categoryId,
      @RequestParam(defaultValue = "") String filter, @RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "25") int size,
      Authentication a) {
    perm.require(a, "PROVIDER_VIEW");
    var where = new StringBuilder(" WHERE p.deleted_at IS NULL");
    var args = new ArrayList<Object>();
    if (serviceId != null) { where.append(" AND ps.service_id=?"); args.add(serviceId); }
    if (categoryId != null) { where.append(" AND s.category_id=?"); args.add(categoryId); }
    switch (filter) {
      case "PENDING_QUALIFICATION" -> where.append(" AND s.requires_qualification=TRUE AND ps.qualification_status='PENDING'");
      case "OUT_OF_RANGE" -> where.append(" AND ((s.min_partner_price IS NOT NULL AND ps.price < s.min_partner_price) OR (s.max_partner_price IS NOT NULL AND ps.price > s.max_partner_price))");
      case "NOT_BOOKABLE" -> where.append(" AND ps.offer_enabled=TRUE AND b.service_id IS NULL");
      case "" -> { }
      default -> throw new IllegalArgumentException("Unknown filter.");
    }
    int safeSize = Math.min(Math.max(size, 1), 100), safePage = Math.max(page, 0);
    Integer total = db.queryForObject("SELECT COUNT(*) " + OFFER_FROM + where, Integer.class, args.toArray());
    var pageArgs = new ArrayList<>(args); pageArgs.add(safeSize); pageArgs.add((long) safePage * safeSize);
    var items = db.queryForList("SELECT " + OFFER_COLUMNS + ", p.business_name, p.public_id, p.status AS provider_status " + OFFER_FROM + where
        + " ORDER BY ps.updated_at DESC, ps.provider_id, ps.service_id LIMIT ? OFFSET ?", pageArgs.toArray());
    return Map.of("items", items, "total", total == null ? 0 : total, "page", safePage);
  }

  private Long partnerUser(long provider) { return db.queryForObject("SELECT user_id FROM providers WHERE id=?", Long.class, provider); }
  private static boolean blank(String s) { return s == null || s.isBlank(); }
}
