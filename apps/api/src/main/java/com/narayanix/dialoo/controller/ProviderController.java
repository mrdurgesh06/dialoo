package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.NotificationService;
import com.narayanix.dialoo.service.Sql;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

/** Provider application + provider dashboard APIs (SRS 10.4, 10.10, 10.14). */
@RestController @RequestMapping("/api/v1")
public class ProviderController {
  public record Apply(@NotBlank @Size(max = 160) String businessName, @NotNull Long categoryId, @Size(max = 1000) String description,
      @NotBlank @Size(max = 500) String address, @NotBlank @Size(max = 100) String city, @NotNull @DecimalMin("0.0") BigDecimal priceFrom,
      @Min(0) @Max(70) int yearsExperience, List<Long> serviceIds, Boolean emergencyAvailable, @DecimalMin("-90") @DecimalMax("90") Double latitude, @DecimalMin("-180") @DecimalMax("180") Double longitude,
      @Size(max = 10) List<Long> categoryIds, @Valid @Size(max = 80) List<OfferDraft> offers,
      @DecimalMin("0.5") @DecimalMax("100") BigDecimal serviceRadiusKm) {
    /** Older clients send one categoryId; newer ones may add more categories. categoryId is always the primary one. */
    public Apply(String businessName, Long categoryId, String description, String address, String city, BigDecimal priceFrom, int yearsExperience,
        List<Long> serviceIds, Boolean emergencyAvailable, Double latitude, Double longitude) {
      this(businessName, categoryId, description, address, city, priceFrom, yearsExperience, serviceIds, emergencyAvailable, latitude, longitude, null, null, null);
    }
    public Apply(String businessName, Long categoryId, String description, String address, String city, BigDecimal priceFrom, int yearsExperience,
        List<Long> serviceIds, Boolean emergencyAvailable, Double latitude, Double longitude, List<Long> categoryIds) {
      this(businessName, categoryId, description, address, city, priceFrom, yearsExperience, serviceIds, emergencyAvailable, latitude, longitude, categoryIds, null, null);
    }
  }
  /** The partner's own terms for one selected service, set in the onboarding wizard. Checked like a later price update. */
  public record OfferDraft(@NotNull Long serviceId, @NotNull @DecimalMin("0.0") @Digits(integer = 8, fraction = 2) BigDecimal price, Boolean enabled,
      @Pattern(regexp = "FIXED|STARTING_FROM|PER_HOUR|PER_UNIT|INSPECTION|CUSTOM_QUOTE") String pricingModel,
      @DecimalMin("0.0") @Digits(integer = 8, fraction = 2) BigDecimal visitCharge, @Min(5) @Max(10080) Integer durationMinutes, Boolean materialsIncluded,
      @Size(max = 500) String notes, @Min(0) @Max(70) Integer experienceYears) {}
  public record ProfileUpdate(@Size(max = 1000) String description, @DecimalMin("0.0") BigDecimal priceFrom, @Size(max = 500) String address, Boolean emergencyAvailable, @Min(0) @Max(7) Integer avatarIndex,
      @Size(min = 2, max = 160) String businessName, @Min(0) @Max(80) Integer yearsExperience,
      @DecimalMin("0.5") @DecimalMax("100") BigDecimal serviceRadiusKm, @Size(max = 300) String businessHours) {}
  public record PlanChoice(@NotNull Long planId) {}

  private final JdbcTemplate db; private final CurrentUser me; private final Sql sql; private final NotificationService notify; private final com.narayanix.dialoo.tracking.TrackingSessionService tracking;
  public ProviderController(JdbcTemplate db, CurrentUser me, Sql sql, NotificationService notify, com.narayanix.dialoo.tracking.TrackingSessionService tracking) { this.db = db; this.me = me; this.sql = sql; this.notify = notify; this.tracking = tracking; }

  @PostMapping("/providers/apply") @org.springframework.transaction.annotation.Transactional
  public Map<String, Object> apply(@Valid @RequestBody Apply r, Authentication a) {
    long uid = me.id(a);
    if (!db.queryForList("SELECT id FROM providers WHERE user_id=?", Long.class, uid).isEmpty()) throw new IllegalArgumentException("Provider application already exists");
    if (db.queryForList("SELECT id FROM categories WHERE id=? AND active=TRUE", Long.class, r.categoryId()).isEmpty()) throw new IllegalArgumentException("Choose a valid category");
    var categories = new java.util.LinkedHashSet<Long>(); categories.add(r.categoryId());
    if (r.categoryIds() != null) for (Long c : r.categoryIds()) if (c != null) categories.add(c);
    if (categories.size() > com.narayanix.dialoo.service.PartnerOffers.MAX_CATEGORIES) throw new IllegalArgumentException("Choose at most 10 categories.");
    for (Long c : categories) if (db.queryForList("SELECT id FROM categories WHERE id=? AND active=TRUE", Long.class, c).isEmpty()) throw new IllegalArgumentException("Choose a valid category");
    List<Long> city = db.queryForList("SELECT id FROM cities WHERE LOWER(name)=LOWER(?) LIMIT 1", Long.class, r.city().trim());
    String publicId = "DL-" + java.util.UUID.randomUUID().toString().replace("-", "").substring(0, 8).toUpperCase();
    long pid = sql.insert("INSERT INTO providers(user_id,business_name,category_id,description,address,city,city_id,price_from,years_experience,status,public_id,emergency_available,verification_level,latitude,longitude) VALUES(?,?,?,?,?,?,?,?,?,'PENDING',?,?,'MOBILE_VERIFIED',?,?)",
      uid, r.businessName().trim(), r.categoryId(), r.description(), r.address().trim(), r.city().trim(), city.isEmpty() ? null : city.get(0), r.priceFrom(), r.yearsExperience(), publicId, Boolean.TRUE.equals(r.emergencyAvailable()), r.latitude(), r.longitude());
    for (Long c : categories) db.update("INSERT INTO provider_categories(provider_id,category_id,is_primary,status,source) VALUES(?,?,?,'ACTIVE','PARTNER')", pid, c, c.equals(r.categoryId()));
    // Services may only come from the chosen categories of the master catalogue; anything else is ignored.
    String inCategories = String.join(",", java.util.Collections.nCopies(categories.size(), "?"));
    if (r.serviceIds() != null) for (Long sid : new java.util.LinkedHashSet<>(r.serviceIds())) {
      if (sid == null) continue;
      var args = new java.util.ArrayList<Object>(List.of(pid, sid)); args.addAll(categories);
      db.update("INSERT IGNORE INTO provider_services(provider_id,service_id,price,offer_enabled,pricing_model,qualification_status) " +
        "SELECT ?,s.id,s.base_price,(s.pricing_type='FIXED_PRICE' AND s.base_price>0)," +
        "CASE s.pricing_type WHEN 'HOURLY' THEN 'PER_HOUR' WHEN 'UNIT_BASED' THEN 'PER_UNIT' WHEN 'INSPECTION_QUOTE' THEN 'INSPECTION' ELSE 'FIXED' END," +
        "IF(s.requires_qualification,'PENDING','NOT_REQUIRED') FROM services s WHERE s.id=? AND s.is_active=TRUE AND s.category_id IN (" + inCategories + ")", args.toArray());
    }
    if (r.offers() != null) for (OfferDraft o : r.offers()) applyOffer(pid, o);
    if (r.serviceRadiusKm() != null) db.update("UPDATE providers SET service_radius_km=? WHERE id=?", r.serviceRadiusKm(), pid);
    db.update("DELETE FROM partner_onboarding_progress WHERE user_id=?", uid);
    db.update("UPDATE users SET role=IF(role='CUSTOMER','PROVIDER',role) WHERE id=?", uid);
    db.update("INSERT INTO provider_verifications(provider_id,verification_type,status) VALUES(?,'IDENTITY','PENDING')", pid);
    Map<String, Object> u = me.row(uid);
    notify.toUser(uid, "PROVIDER_APPLIED", "Application received", "Your provider application is under review. We will notify you after approval.", "PROVIDER", pid, "PROVIDER", "NORMAL");
    notify.toStaff("PROVIDER_APPLIED", "New provider application", r.businessName().trim() + " (" + u.get("full_name") + ", " + u.get("phone") + ") applied. Please review.", "PROVIDER", pid, "HIGH");
    return Map.of("message", "Provider application submitted for review", "status", "PENDING", "providerId", pid, "publicId", publicId);
  }

  /** Applies wizard pricing to a service the application just added; services outside the chosen categories were never added. */
  private void applyOffer(long pid, OfferDraft o) {
    var rows = db.queryForList("""
      SELECT s.pricing_type,s.min_partner_price,s.max_partner_price FROM provider_services ps JOIN services s ON s.id=ps.service_id
      WHERE ps.provider_id=? AND ps.service_id=?
      """, pid, o.serviceId());
    if (rows.isEmpty()) return;
    var s = rows.getFirst();
    boolean enabled = o.enabled() == null || o.enabled();
    var d = com.narayanix.dialoo.service.PartnerOffers.validate((String) s.get("pricing_type"), null, o.price(), enabled,
        new com.narayanix.dialoo.service.PartnerOffers.Details(o.pricingModel(), o.visitCharge(), o.durationMinutes(), o.materialsIncluded(), o.notes(), o.experienceYears(), true));
    BigDecimal min = (BigDecimal) s.get("min_partner_price"), max = (BigDecimal) s.get("max_partner_price");
    if (enabled && ((min != null && o.price().compareTo(min) < 0) || (max != null && o.price().compareTo(max) > 0))) {
      throw new IllegalArgumentException("A service price is outside the allowed range. You can request an exception after approval.");
    }
    db.update("""
      UPDATE provider_services SET price=?,offer_enabled=?,pricing_model=?,visit_charge=COALESCE(?,0),duration_minutes=?,materials_included=?,
        notes=NULLIF(?,''),experience_years=? WHERE provider_id=? AND service_id=?
      """, o.price(), enabled, d.pricingModel(), d.visitCharge(), d.durationMinutes(), d.materialsIncluded(), d.notes(), d.experienceYears(), pid, o.serviceId());
  }

  @GetMapping("/provider/me") public Map<String, Object> mine(Authentication a) {
    var rows = db.queryForList("SELECT p.*,c.name category,c.name_hi category_hi,c.icon category_icon FROM providers p JOIN categories c ON c.id=p.category_id WHERE p.user_id=?", me.id(a));
    if (rows.isEmpty()) throw new IllegalArgumentException("No provider application exists for this account");
    var out = new java.util.LinkedHashMap<String, Object>(rows.get(0));
    // category/category_hi/category_icon stay the primary category for older app versions.
    out.put("categories", db.queryForList("""
        SELECT c.id,c.name,c.name_hi,c.slug,c.icon,pc.is_primary,pc.status FROM provider_categories pc JOIN categories c ON c.id=pc.category_id
        WHERE pc.provider_id=? AND pc.status='ACTIVE' ORDER BY pc.is_primary DESC,c.display_order,c.name
        """, out.get("id")));
    return out;
  }

  @PatchMapping("/provider/me") public Map<String, Object> update(@Valid @RequestBody ProfileUpdate r, Authentication a) {
    if (r.businessName() != null && r.businessName().trim().length() < 2) {
      throw new IllegalArgumentException("Enter a business name with at least two characters.");
    }
    int n = db.update("UPDATE providers SET description=COALESCE(?,description), price_from=COALESCE(?,price_from), address=COALESCE(?,address), emergency_available=COALESCE(?,emergency_available), avatar_index=COALESCE(?,avatar_index), business_name=COALESCE(?,business_name), years_experience=COALESCE(?,years_experience), service_radius_km=COALESCE(?,service_radius_km), business_hours=COALESCE(?,business_hours), version=version+1 WHERE user_id=?",
      r.description(), r.priceFrom(), r.address(), r.emergencyAvailable(), r.avatarIndex(), r.businessName() == null ? null : r.businessName().trim(),
      r.yearsExperience(), r.serviceRadiusKm(), r.businessHours(), me.id(a));
    if (n == 0) throw new IllegalArgumentException("Provider profile not found");
    return mine(a);
  }

  @GetMapping("/provider/bookings") public List<Map<String, Object>> bookings(@RequestParam(required = false) String status, Authentication a) {
    String filter = status == null || status.isBlank() ? "" : " AND b.status=?";
    String q = "SELECT b.id,b.booking_code,b.status,b.created_at,b.service_address,b.description,b.total_amount,b.service_amount,b.payment_status,b.urgency,b.scheduled_at,b.expires_at,b.contact_name,bps.pricing_type AS snapshot_pricing_type,(SELECT COUNT(*) FROM inspection_quotations iq WHERE iq.booking_id=b.id AND iq.status='APPROVED') AS inspection_repair_approved," +
      // the consumer's number and the arrival instructions are released only once the Dialoo Partner has accepted the job
      "CASE WHEN b.status IN ('ACCEPTED','ON_THE_WAY','IN_PROGRESS','COMPLETED') THEN b.contact_phone END AS contact_phone,CASE WHEN b.status IN ('ACCEPTED','ON_THE_WAY','IN_PROGRESS') THEN b.partner_instructions END AS partner_instructions,b.booked_for_other," +
      "u.full_name AS customer_name,c.name AS category,c.name_hi AS category_hi,c.icon AS category_icon,s.name AS service_name,s.name_hi AS service_name_hi " +
      "FROM bookings b JOIN providers p ON p.id=b.provider_id JOIN users u ON u.id=b.customer_id JOIN categories c ON c.id=b.category_id LEFT JOIN services s ON s.id=b.service_id LEFT JOIN booking_price_snapshots bps ON bps.booking_id=b.id " +
      "WHERE p.user_id=?" + filter + " ORDER BY FIELD(b.status,'REQUESTED','ACCEPTED','ON_THE_WAY','IN_PROGRESS','COMPLETED','CANCELLED','REJECTED','EXPIRED'), b.created_at DESC LIMIT 100";
    return filter.isEmpty() ? db.queryForList(q, me.id(a)) : db.queryForList(q, me.id(a), status.toUpperCase());
  }

  @GetMapping("/provider/summary") public Map<String, Object> summary(Authentication a) {
    long uid = me.id(a);
    return db.queryForMap("SELECT p.status AS profile_status, p.available_now, p.average_rating, p.review_count, p.completed_jobs_count, " +
      "(SELECT COUNT(*) FROM bookings b WHERE b.provider_id=p.id AND b.status='REQUESTED') AS new_requests, " +
      "(SELECT COUNT(*) FROM bookings b WHERE b.provider_id=p.id AND b.status IN ('ACCEPTED','ON_THE_WAY','IN_PROGRESS')) AS active_jobs, " +
      "(SELECT COALESCE(SUM(COALESCE(b.final_amount,b.total_amount)),0) FROM bookings b WHERE b.provider_id=p.id AND b.status='COMPLETED' AND b.completed_at>=UTC_DATE() AND b.completed_at<UTC_DATE()+INTERVAL 1 DAY) AS earnings_today, " +
      "(SELECT COALESCE(SUM(COALESCE(b.final_amount,b.total_amount)),0) FROM bookings b WHERE b.provider_id=p.id AND b.status='COMPLETED') AS earnings_total, " +
      "(SELECT COALESCE(SUM(COALESCE(b.final_amount,b.total_amount)),0) FROM bookings b WHERE b.provider_id=p.id AND b.status='COMPLETED' AND b.payment_status<>'PAID') AS unpaid_total " +
      ",(SELECT COUNT(*) FROM inspection_quotations iq JOIN bookings b ON b.id=iq.booking_id WHERE b.provider_id=p.id AND b.status='ON_THE_WAY' AND iq.status='SUBMITTED' AND iq.expires_at>UTC_TIMESTAMP()) AS pending_quotations " +
      ",(SELECT COUNT(*) FROM booking_additional_work w JOIN bookings b ON b.id=w.booking_id WHERE b.provider_id=p.id AND b.status='IN_PROGRESS' AND w.status='PENDING') AS pending_adjustments " +
      ",(SELECT COALESCE(SUM(COALESCE(b.final_amount,b.total_amount)),0) FROM bookings b WHERE b.provider_id=p.id AND b.status='COMPLETED' AND b.payment_status='PAID') AS recorded_service_payments " +
      "FROM providers p WHERE p.user_id=?", uid);
  }

  @PatchMapping("/provider/availability") public Map<String, Object> availability(@RequestBody Map<String, Boolean> body, Authentication a) {
    Boolean available = body.get("availableNow");
    if (available == null) throw new IllegalArgumentException("availableNow is required");
    int n = db.update("UPDATE providers SET available_now=? WHERE user_id=? AND status='APPROVED'", available, me.id(a));
    if (n == 0) throw new IllegalArgumentException("Only approved providers can change availability");
    // Going offline removes the partner from nearby results at once. Any ACTIVE journey is deliberately NOT touched here:
    // a booking already ON_THE_WAY keeps sharing location until arrival / cancellation (business rule, never silently dropped).
    if (!available) tracking.clearPresenceForUser(me.id(a));
    return Map.of("availableNow", available);
  }

  public record Presence(@jakarta.validation.constraints.NotNull @jakarta.validation.constraints.DecimalMin("-90") @jakarta.validation.constraints.DecimalMax("90") Double latitude,
                         @jakarta.validation.constraints.NotNull @jakarta.validation.constraints.DecimalMin("-180") @jakarta.validation.constraints.DecimalMax("180") Double longitude,
                         @jakarta.validation.constraints.DecimalMin("0") Double accuracy) {}

  /** Online partner without an active journey: low-frequency position used only for nearby discovery (never shown to customers as coordinates). */
  @PostMapping("/provider/location") public Map<String, Object> presence(@Valid @RequestBody Presence r, Authentication a) {
    tracking.recordPresence(me.id(a), r.latitude(), r.longitude(), r.accuracy());
    return Map.of("ok", true);
  }

  /** Derived partner state: OFFLINE | AVAILABLE | LOCATION_UNAVAILABLE | BUSY | ON_THE_WAY. */
  @GetMapping("/provider/location/status") public Map<String, Object> presenceStatus(Authentication a) {
    long uid = me.id(a);
    var p = db.queryForList("SELECT p.id,p.available_now,TIMESTAMPDIFF(SECOND,l.updated_at,UTC_TIMESTAMP()) AS age_s FROM providers p LEFT JOIN provider_live_location l ON l.provider_id=p.id WHERE p.user_id=?", uid);
    if (p.isEmpty()) throw new IllegalArgumentException("Provider profile not found");
    long pid = ((Number) p.get(0).get("id")).longValue();
    String state;
    if (!Boolean.TRUE.equals(p.get(0).get("available_now"))) state = "OFFLINE";
    else if (!db.queryForList("SELECT 1 FROM tracking_sessions WHERE provider_id=? AND status='ACTIVE'", pid).isEmpty()) state = "ON_THE_WAY";
    else if (!db.queryForList("SELECT 1 FROM bookings WHERE provider_id=? AND status IN ('ON_THE_WAY','IN_PROGRESS')", pid).isEmpty()) state = "BUSY";
    else if (p.get(0).get("age_s") != null && ((Number) p.get(0).get("age_s")).longValue() <= 300) state = "AVAILABLE";
    else state = "LOCATION_UNAVAILABLE";
    java.util.Map<String, Object> m = new java.util.LinkedHashMap<>(); m.put("state", state); m.put("lastLocationAgeSeconds", p.get(0).get("age_s")); return m;
  }

  @GetMapping("/provider/subscription") public Map<String, Object> subscription(Authentication a) {
    var rows = db.queryForList("SELECT ps.id,ps.status,ps.current_period_end,sp.name AS plan,sp.name_hi AS plan_hi,sp.price,sp.features,sp.features_hi FROM provider_subscriptions ps JOIN subscription_plans sp ON sp.id=ps.plan_id JOIN providers p ON p.id=ps.provider_id WHERE p.user_id=? ORDER BY ps.id DESC LIMIT 1", me.id(a));
    return rows.isEmpty() ? Map.of("status", "NONE") : rows.get(0);
  }

  /** Existing free plans remain selectable while paid subscription actions are disabled. */
  @PostMapping("/provider/subscription") public Map<String, Object> choosePlan(@Valid @RequestBody PlanChoice r, Authentication a) {
    long uid = me.id(a);
    var plan = db.queryForList("SELECT id,name,price FROM subscription_plans WHERE id=? AND active=TRUE", r.planId());
    var prov = db.queryForList("SELECT id FROM providers WHERE user_id=?", Long.class, uid);
    if (plan.isEmpty() || prov.isEmpty()) throw new IllegalArgumentException("Plan or provider profile not found");
    BigDecimal price = (BigDecimal) plan.get(0).get("price");
    if (price.signum() > 0) {
      return Map.of("status", "DISABLED", "revenueMode", "FREE", "message", "Paid plans are disabled.");
    }
    db.update("UPDATE provider_subscriptions SET status='CANCELLED' WHERE provider_id=? AND status IN ('TRIAL','ACTIVE','PAST_DUE')", prov.get(0));
    sql.insert("INSERT INTO provider_subscriptions(provider_id,plan_id,status,current_period_end) VALUES(?,?,'ACTIVE',DATE_ADD(UTC_TIMESTAMP(), INTERVAL 30 DAY))", prov.get(0), r.planId());
    return Map.of("status", "ACTIVE", "message", "Free plan activated.");
  }
}
