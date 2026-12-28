package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.NotificationService;
import com.narayanix.dialoo.service.PartnerOffers;
import com.narayanix.dialoo.service.PermissionService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import jakarta.validation.constraints.PositiveOrZero;
import jakarta.validation.constraints.Positive;
import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class ServicePricingController {
  /**
   * Partner rate upsert. Columns are qualified because MySQL 8.0 rejects an unqualified column next to the
   * "requested" row alias as ambiguous; the version only moves when the price or the switch really changes.
   * Assignments run left to right, so the comparison still sees the old row. Exercised against MySQL in MigrationUpgradeMySqlTest.
   */
  static final String UPSERT_OFFER = """
      INSERT INTO provider_services(provider_id,service_id,price,offer_enabled) VALUES(?,?,?,?) AS requested
      ON DUPLICATE KEY UPDATE
        pricing_version=pricing_version+IF(NOT (provider_services.price <=> requested.price)
          OR NOT (provider_services.offer_enabled <=> requested.offer_enabled),1,0),
        provider_services.price=requested.price, provider_services.offer_enabled=requested.offer_enabled
      """;
  public static String upsertOfferSql() { return UPSERT_OFFER; }

  /**
   * Upsert with the partner's offer details. Null details keep the stored value (older clients send only price and
   * enabled). The version moves when anything the checkout quote depends on changes: price, switch, model or visit charge.
   */
  static final String UPSERT_OFFER_DETAILS = """
      INSERT INTO provider_services(provider_id,service_id,price,offer_enabled,pricing_model,visit_charge,duration_minutes,
        materials_included,notes,experience_years,available,qualification_status)
      VALUES(?,?,?,?,?,COALESCE(?,0),?,?,?,?,COALESCE(?,TRUE),?) AS requested
      ON DUPLICATE KEY UPDATE
        pricing_version=pricing_version+IF(NOT (provider_services.price <=> requested.price)
          OR NOT (provider_services.offer_enabled <=> requested.offer_enabled)
          OR NOT (provider_services.pricing_model <=> requested.pricing_model)
          OR (? IS NOT NULL AND NOT (provider_services.visit_charge <=> requested.visit_charge))
          OR (? IS NOT NULL AND NOT (provider_services.available <=> requested.available)),1,0),
        provider_services.price=requested.price, provider_services.offer_enabled=requested.offer_enabled,
        provider_services.pricing_model=requested.pricing_model,
        provider_services.visit_charge=IF(? IS NULL,provider_services.visit_charge,requested.visit_charge),
        provider_services.duration_minutes=COALESCE(requested.duration_minutes,provider_services.duration_minutes),
        provider_services.materials_included=COALESCE(requested.materials_included,provider_services.materials_included),
        provider_services.notes=IF(? IS NULL,provider_services.notes,NULLIF(requested.notes,'')),
        provider_services.experience_years=COALESCE(requested.experience_years,provider_services.experience_years),
        provider_services.available=IF(? IS NULL,provider_services.available,requested.available)
      """;

  public record Boundaries(
      @PositiveOrZero @Digits(integer=8, fraction=2) BigDecimal minimum,
      @PositiveOrZero @Digits(integer=8, fraction=2) BigDecimal recommended,
      @PositiveOrZero @Digits(integer=8, fraction=2) BigDecimal maximum,
      @Pattern(regexp="FIXED_PRICE|HOURLY|UNIT_BASED|INSPECTION_QUOTE") String pricingType,
      @Min(1) @Max(10080) Integer minimumMinutes,
      @Min(1) @Max(10080) Integer estimatedMinutes,
      @Min(1) @Max(1440) Integer incrementMinutes,
      @Size(max=40) String unit,
      @Positive @Digits(integer=6,fraction=2) BigDecimal minimumUnits,
      @Pattern(regexp="SEPARATE|CREDIT_ON_APPROVAL") String inspectionFeePolicy,
      @Size(max=500) String includedEn, @Size(max=500) String includedHi,
      @Size(max=500) String excludedEn, @Size(max=500) String excludedHi) {}

  /** price and enabled are what older app versions send; the other fields are optional partner details. */
  public record Offer(
      @NotNull @PositiveOrZero @Digits(integer=8, fraction=2) BigDecimal price,
      @NotNull Boolean enabled,
      @Pattern(regexp="FIXED|STARTING_FROM|PER_HOUR|PER_UNIT|INSPECTION|CUSTOM_QUOTE") String pricingModel,
      @PositiveOrZero @Digits(integer=8, fraction=2) BigDecimal visitCharge,
      @Min(5) @Max(10080) Integer durationMinutes,
      Boolean materialsIncluded,
      @Size(max=500) String notes,
      @Min(0) @Max(70) Integer experienceYears,
      Boolean available) {
    public Offer(BigDecimal price, Boolean enabled) { this(price, enabled, null, null, null, null, null, null, null); }
  }

  public record PriceException(
      @NotNull @PositiveOrZero @Digits(integer=8, fraction=2) BigDecimal price,
      @NotBlank @Size(max=500) String reason, @Positive Long locationPolicyId) {}

  public record Decision(@NotNull Boolean approved, @Size(max=500) String reason) {}

  private final JdbcTemplate db;
  private final CurrentUser user;
  private final PermissionService permissions;
  private final AuditService audit;
  private final NotificationService notify;

  public ServicePricingController(JdbcTemplate db, CurrentUser user, PermissionService permissions, AuditService audit, NotificationService notify) {
    this.db = db;
    this.user = user;
    this.permissions = permissions;
    this.audit = audit;
    this.notify = notify;
  }

  /**
   * Every active service in every category the partner works in. {@code listed} says whether the partner has added
   * it to their services; {@code bookable} whether customers can book it right now.
   */
  @GetMapping("/provider/service-pricing")
  public List<Map<String, Object>> partnerOffers(Authentication actor) {
    var rows = db.queryForList("""
      SELECT s.id, s.name, s.name_hi, s.description, s.pricing_type, s.unit_label, COALESCE(ps.price,s.recommended_partner_price,s.base_price) AS price,
             s.min_partner_price, s.max_partner_price, s.recommended_partner_price,
             COALESCE(ps.offer_enabled, FALSE) AS enabled,
             (bookable.service_id IS NOT NULL AND p.status='APPROVED') AS bookable,
             (ps.service_id IS NOT NULL) AS listed, p.status AS provider_status,
             c.id AS category_id, c.name AS category, c.name_hi AS category_hi, c.icon AS category_icon,
             ps.pricing_model, COALESCE(ps.visit_charge,0) AS visit_charge,
             COALESCE(ps.duration_minutes,s.duration_minutes) AS duration_minutes, s.duration_minutes AS catalogue_duration_minutes,
             ps.materials_included, ps.notes, ps.experience_years, COALESCE(ps.available,TRUE) AS available,
             s.requires_qualification,
             CASE WHEN ps.service_id IS NULL THEN IF(s.requires_qualification,'PENDING','NOT_REQUIRED') ELSE ps.qualification_status END AS qualification_status,
             ps.qualification_note, ps.updated_at
      FROM providers p
      JOIN provider_categories pc ON pc.provider_id=p.id AND pc.status='ACTIVE'
      JOIN categories c ON c.id=pc.category_id AND c.active=TRUE
      JOIN services s ON s.category_id=pc.category_id AND s.is_active=TRUE
      LEFT JOIN provider_services ps ON ps.provider_id=p.id AND ps.service_id=s.id
      LEFT JOIN v_bookable_service_offers bookable ON bookable.provider_id=p.id AND bookable.service_id=s.id
      WHERE p.user_id=? AND p.deleted_at IS NULL
      ORDER BY pc.is_primary DESC, c.display_order, c.name, s.name, s.id
      """, user.id(actor));
    for (var r : rows) {
      String type = (String) r.get("pricing_type");
      r.put("allowed_pricing_models", PartnerOffers.allowedModels(type));
      if (r.get("pricing_model") == null) r.put("pricing_model", PartnerOffers.defaultModel(type));
    }
    return rows;
  }

  /** Removes a service from the partner's services. Bookings already made keep their own price snapshot. */
  @DeleteMapping("/provider/service-pricing/{id}")
  @Transactional
  public Map<String, Object> removeOffer(@PathVariable long id, Authentication actor) {
    long provider = providerId(actor);
    int removed = db.update("DELETE FROM provider_services WHERE provider_id=? AND service_id=?", provider, id);
    if (removed == 0) throw new IllegalArgumentException("This service is not in your services.");
    audit.log(user.id(actor), "PARTNER_SERVICE_REMOVED", "SERVICE", String.valueOf(id), "provider=" + provider, null);
    return Map.of("id", id, "removed", true);
  }

  private long providerId(Authentication actor) {
    var ids = db.queryForList("SELECT id FROM providers WHERE user_id=? AND deleted_at IS NULL", Long.class, user.id(actor));
    if (ids.isEmpty()) throw new IllegalArgumentException("No provider application exists for this account");
    return ids.getFirst();
  }

  @PutMapping("/provider/service-pricing/{id}")
  @Transactional
  public Map<String, Object> storeOffer(@PathVariable long id, @Valid @RequestBody Offer offer, Authentication actor) {
    var policy = lockEligibleOffer(id, actor);
    var details = PartnerOffers.validate((String) policy.get("pricing_type"), (String) policy.get("stored_model"), offer.price(), offer.enabled(),
        new PartnerOffers.Details(offer.pricingModel(), offer.visitCharge(), offer.durationMinutes(), offer.materialsIncluded(),
            offer.notes(), offer.experienceYears(), offer.available()));
    if (offer.enabled() && outsideRange(policy, offer.price()) && db.queryForList("""
      SELECT id FROM partner_price_exceptions WHERE provider_id=? AND service_id=?
        AND policy_version=? AND proposed_price=? AND status='APPROVED' AND location_policy_id IS NULL
      """, Long.class, policy.get("id"), id, policy.get("pricing_policy_version"), offer.price()).isEmpty()) {
      throw new IllegalArgumentException("Request a price exception before publishing this rate.");
    }
    boolean needsQualification = Boolean.TRUE.equals(policy.get("requires_qualification")) || Integer.valueOf(1).equals(policy.get("requires_qualification"));
    db.update(UPSERT_OFFER_DETAILS, policy.get("id"), id, offer.price(), offer.enabled(), details.pricingModel(), details.visitCharge(),
        details.durationMinutes(), details.materialsIncluded(), details.notes() == null ? null : details.notes(), details.experienceYears(),
        details.available(), needsQualification ? "PENDING" : "NOT_REQUIRED",
        details.visitCharge(), details.available(), details.visitCharge(), details.notes(), details.available());
    var out = new java.util.HashMap<String, Object>(Map.of("id", id, "price", offer.price(), "enabled", offer.enabled(), "pricingModel", details.pricingModel()));
    out.put("bookable", !db.queryForList("""
        SELECT 1 FROM v_bookable_service_offers o JOIN providers p ON p.id=o.provider_id
        WHERE o.provider_id=? AND o.service_id=? AND p.status='APPROVED'
        """, policy.get("id"), id).isEmpty());
    return out;
  }

  private Map<String, Object> lockEligibleOffer(long id, Authentication actor) {
    var eligible = db.queryForList("""
      SELECT p.id, s.min_partner_price, s.max_partner_price, s.pricing_policy_version, s.pricing_type, s.requires_qualification,
             (SELECT ps.pricing_model FROM provider_services ps WHERE ps.provider_id=p.id AND ps.service_id=s.id) AS stored_model
      FROM providers p
      JOIN provider_categories pc ON pc.provider_id=p.id AND pc.status='ACTIVE'
      JOIN categories c ON c.id=pc.category_id AND c.active=TRUE
      JOIN services s ON s.category_id=pc.category_id
      WHERE p.user_id=? AND p.deleted_at IS NULL AND s.id=? AND s.is_active=TRUE
      FOR UPDATE
      """, user.id(actor), id);
    if (eligible.isEmpty()) throw new IllegalArgumentException("This service is unavailable for your category.");
    return eligible.getFirst();
  }

  private static boolean outsideRange(Map<String, Object> policy, BigDecimal rate) {
    return outOfOrder((BigDecimal) policy.get("min_partner_price"), rate)
        || outOfOrder(rate, (BigDecimal) policy.get("max_partner_price"));
  }

  @PostMapping("/provider/service-pricing/{id}/exceptions")
  @Transactional
  public Map<String, Object> requestException(@PathVariable long id, @Valid @RequestBody PriceException request, Authentication actor) {
    var policy = lockEligibleOffer(id, actor);
    var bounds=policy;
    if (request.locationPolicyId()!=null) {
      var rows=db.queryForList("""
        SELECT minimum_rate AS min_partner_price,maximum_rate AS max_partner_price
        FROM service_location_price_policies WHERE id=? AND service_id=?
          AND effective_from<=UTC_TIMESTAMP() AND (effective_until IS NULL OR effective_until>UTC_TIMESTAMP())
        """,request.locationPolicyId(),id);
      if (rows.isEmpty()) throw new IllegalArgumentException("Choose a current location policy for this service.");
      bounds=rows.getFirst();
    }
    if (!outsideRange(bounds, request.price())) throw new IllegalArgumentException("This rate is already permitted.");
    db.update("""
      INSERT INTO partner_price_exceptions(provider_id,service_id,policy_version,proposed_price,reason,location_policy_id)
      VALUES(?,?,?,?,?,?) ON DUPLICATE KEY UPDATE id=id
      """, policy.get("id"), id, policy.get("pricing_policy_version"), request.price(), request.reason().trim(), request.locationPolicyId());
    return db.queryForMap("""
      SELECT id,status FROM partner_price_exceptions
      WHERE provider_id=? AND service_id=? AND policy_version=? AND proposed_price=? AND location_policy_id <=> ?
      """, policy.get("id"), id, policy.get("pricing_policy_version"), request.price(),request.locationPolicyId());
  }

  @GetMapping("/provider/service-pricing/{id}/exceptions")
  public List<Map<String,Object>> ownExceptionHistory(@PathVariable long id, Authentication actor) {
    return db.queryForList("""
      SELECT e.id,e.location_policy_id,e.proposed_price,e.reason,e.status,e.policy_version,e.requested_at,e.reviewed_at,e.decision_reason
      FROM partner_price_exceptions e JOIN providers p ON p.id=e.provider_id
      WHERE p.user_id=? AND p.deleted_at IS NULL AND e.service_id=?
      ORDER BY e.id DESC LIMIT 50
      """,user.id(actor),id);
  }

  @GetMapping("/admin/service-price-exceptions/history")
  public List<Map<String,Object>> reviewedExceptions(Authentication actor) {
    permissions.require(actor, "CATALOG_MANAGE");
    return db.queryForList("""
      SELECT e.id,e.location_policy_id,e.proposed_price,e.reason,e.status,e.policy_version,e.requested_at,e.reviewed_at,e.reviewed_by,
        e.decision_reason,p.business_name,s.name AS service_name,u.full_name AS reviewer_name
      FROM partner_price_exceptions e JOIN providers p ON p.id=e.provider_id
      JOIN services s ON s.id=e.service_id LEFT JOIN users u ON u.id=e.reviewed_by
      WHERE e.status IN ('APPROVED','REJECTED') ORDER BY e.reviewed_at DESC,e.id DESC LIMIT 100
      """);
  }

  @GetMapping("/admin/service-price-exceptions")
  public List<Map<String, Object>> pendingExceptions(Authentication actor) {
    permissions.require(actor, "CATALOG_MANAGE");
    return db.queryForList("""
      SELECT e.id, e.location_policy_id,e.proposed_price, e.reason, e.requested_at, p.business_name, s.name AS service_name
      FROM partner_price_exceptions e JOIN providers p ON p.id=e.provider_id
      JOIN services s ON s.id=e.service_id AND s.pricing_policy_version=e.policy_version AND s.is_active=TRUE
      WHERE e.status='PENDING' AND p.deleted_at IS NULL
      ORDER BY e.requested_at,e.id LIMIT 100
      """);
  }

  @PutMapping("/admin/service-price-exceptions/{id}")
  @Transactional
  public Map<String, Object> reviewException(@PathVariable long id, @Valid @RequestBody Decision decision,
      Authentication actor, HttpServletRequest request) {
    permissions.require(actor, "CATALOG_MANAGE");
    long admin = user.id(actor);
    String status = decision.approved() ? "APPROVED" : "REJECTED";
    int updated = db.update("""
      UPDATE partner_price_exceptions e JOIN services s ON s.id=e.service_id
        AND s.pricing_policy_version=e.policy_version AND s.is_active=TRUE
      JOIN providers p ON p.id=e.provider_id AND p.deleted_at IS NULL
      SET e.status=?, e.reviewed_by=?, e.reviewed_at=UTC_TIMESTAMP(), e.decision_reason=?
      WHERE e.id=? AND e.status='PENDING'
        AND (?=FALSE OR e.location_policy_id IS NULL OR EXISTS (
          SELECT 1 FROM service_location_price_policies l WHERE l.id=e.location_policy_id AND l.service_id=e.service_id
            AND l.effective_from<=UTC_TIMESTAMP() AND (l.effective_until IS NULL OR l.effective_until>UTC_TIMESTAMP())))
      """, status, admin, decision.reason() == null ? null : decision.reason().trim(), id,decision.approved());
    if (updated != 1) throw new IllegalArgumentException("This request is no longer pending under the current pricing policy.");
    audit.log(admin, "SERVICE_PRICE_EXCEPTION_REVIEWED", "SERVICE_PRICE_EXCEPTION", String.valueOf(id),
      status, request.getRemoteAddr());
    Long partner = db.queryForObject("""
      SELECT p.user_id FROM partner_price_exceptions e JOIN providers p ON p.id=e.provider_id WHERE e.id=?
      """,Long.class,id);
    notify.toUser(partner, "PRICE_EXCEPTION_"+status, "Service pricing exception",
      decision.approved() ? "Your requested service rate was approved." : "Your requested service rate was declined.",
      "SERVICE_PRICE_EXCEPTION",id,"PROVIDER","NORMAL");
    return Map.of("id", id, "status", status);
  }

  @PutMapping("/admin/services/{id}/pricing")
  @Transactional
  public Map<String, Object> storePolicy(@PathVariable long id, @Valid @RequestBody Boundaries policy,
      Authentication actor, HttpServletRequest request) {
    permissions.require(actor, "CATALOG_MANAGE");
    if (outOfOrder(policy.minimum(), policy.maximum()) || outOfOrder(policy.minimum(), policy.recommended())
        || outOfOrder(policy.recommended(), policy.maximum())) {
      throw new IllegalArgumentException("The recommended price must be within the permitted range.");
    }
    var rows = db.queryForList("SELECT pricing_type,unit_label FROM services WHERE id=? FOR UPDATE",id);
    if (rows.isEmpty()) throw new IllegalArgumentException("Service not found.");
    var current = rows.getFirst();
    String type = policy.pricingType();
    if (type == null) {
      db.update("""
        UPDATE services SET pricing_policy_version=pricing_policy_version+
          IF(min_partner_price <=> ? AND recommended_partner_price <=> ? AND max_partner_price <=> ?,0,1),
          min_partner_price=?,recommended_partner_price=?,max_partner_price=? WHERE id=?
        """, policy.minimum(),policy.recommended(),policy.maximum(),policy.minimum(),policy.recommended(),policy.maximum(),id);
    } else {
      boolean inspection = "INSPECTION_QUOTE".equals(type);
      boolean hourly = "HOURLY".equals(type), unitBased = "UNIT_BASED".equals(type);
      String unit = unitBased && policy.unit() != null ? policy.unit().trim() : null;
      if (hourly && (policy.minimumMinutes() == null || policy.estimatedMinutes() == null || policy.incrementMinutes() == null)) {
        throw new IllegalArgumentException("Hourly pricing needs a minimum, estimate and billing increment.");
      }
      if (hourly) {
        int increment = policy.incrementMinutes();
        int minutes = Math.max(policy.minimumMinutes(),policy.estimatedMinutes());
        if (((minutes+increment-1)/increment)*increment > 10080) throw new IllegalArgumentException("Rounded duration exceeds seven days.");
      }
      if (unitBased && (unit == null || unit.isEmpty() || policy.minimumUnits() == null)) {
        throw new IllegalArgumentException("Unit pricing needs a unit label and minimum quantity.");
      }
      if (!type.equals(current.get("pricing_type")) || !java.util.Objects.equals(unit,current.get("unit_label"))) {
        db.update("UPDATE provider_services SET offer_enabled=FALSE,pricing_version=pricing_version+1 WHERE service_id=? AND offer_enabled=TRUE",id);
      }
      db.update("""
        UPDATE services SET pricing_policy_version=pricing_policy_version+1,
          min_partner_price=?,recommended_partner_price=?,max_partner_price=?,pricing_type=?,
          min_billable_minutes=?,estimated_billable_minutes=?,billing_increment_minutes=?,unit_label=?,min_billable_units=?,
          inspection_fee_policy=?,inspection_scope_en=?,inspection_scope_hi=?,inspection_excluded_en=?,inspection_excluded_hi=?
        WHERE id=?
        """,policy.minimum(),policy.recommended(),policy.maximum(),type,hourly ? policy.minimumMinutes() : null,
        hourly ? policy.estimatedMinutes() : null,hourly ? policy.incrementMinutes() : null,unit,
        unitBased ? policy.minimumUnits() : null,
        inspection && policy.inspectionFeePolicy() != null ? policy.inspectionFeePolicy() : "SEPARATE",
        inspection ? policy.includedEn() : null, inspection ? policy.includedHi() : null,
        inspection ? policy.excludedEn() : null, inspection ? policy.excludedHi() : null,id);
    }
    audit.log(user.id(actor), "SERVICE_PRICING_UPDATED", "SERVICE", String.valueOf(id),
      policy.toString(), request.getRemoteAddr());
    return Map.of("id", id);
  }

  static boolean outOfOrder(BigDecimal lower, BigDecimal higher) {
    return lower != null && higher != null && lower.compareTo(higher) > 0;
  }
}
