package com.narayanix.dialoo.service;

import java.math.BigDecimal;
import java.security.SecureRandom;
import java.sql.Timestamp;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Booking state machine + notifications. Every transition is validated on the server (SRS 10.8),
 * applied with an optimistic conditional update, written to booking_status_history, and announced to
 * the customer, the provider and all admins.
 */
@Service
public class BookingService {
  public static final Set<String> TERMINAL = Set.of("COMPLETED", "REJECTED", "CANCELLED", "EXPIRED");
  private static final Map<String, Set<String>> NEXT = Map.of(
    "REQUESTED", Set.of("ACCEPTED", "REJECTED", "CANCELLED", "EXPIRED"),
    "ACCEPTED", Set.of("ON_THE_WAY", "CANCELLED"),
    "ON_THE_WAY", Set.of("IN_PROGRESS", "CANCELLED"),
    "IN_PROGRESS", Set.of("COMPLETED"));

  public record CreateRequest(long providerId, Long serviceId, String serviceAddress, String description, String scheduledAt,
                              String urgency, String couponCode, String contactName, String contactPhone, Double latitude, Double longitude,
                              String label, String landmark, String locality, String city, String district, String state, String pincode,
                              String partnerInstructions, boolean forSomeoneElse, Long sourceAddressId, String quoteToken) {
    /** Original 11-argument form, kept so existing callers and tests compile unchanged. */
    public CreateRequest(long providerId, Long serviceId, String serviceAddress, String description, String scheduledAt,
                         String urgency, String couponCode, String contactName, String contactPhone, Double latitude, Double longitude) {
      this(providerId, serviceId, serviceAddress, description, scheduledAt, urgency, couponCode, contactName, contactPhone, latitude, longitude,
           null, null, null, null, null, null, null, null, false, null, null);
    }
  }

  private final JdbcTemplate db; private final Sql sql; private final NotificationService notify; private final PricingService pricing; private final SettingsService settings; private final TrackingService routes; private final com.narayanix.dialoo.tracking.TrackingSessionService journeys; private final ServiceAreaService areas;
  private final JwtService jwt;
  private final SecureRandom random = new SecureRandom();

  public BookingService(JdbcTemplate db, Sql sql, NotificationService notify, PricingService pricing, SettingsService settings, TrackingService routes, com.narayanix.dialoo.tracking.TrackingSessionService journeys, ServiceAreaService areas, JwtService jwt) {
    this.jwt = jwt;
    this.areas = areas; this.routes = routes; this.journeys = journeys; this.db = db; this.sql = sql; this.notify = notify; this.pricing = pricing; this.settings = settings;
  }

  @Transactional
  public Map<String, Object> create(long customerId, CreateRequest r) {
    return create(customerId,r,null,null);
  }

  @Transactional
  public Map<String, Object> create(long customerId, CreateRequest r, Integer requestedMinutes, BigDecimal requestedQuantity) {
    List<Map<String, Object>> pr = db.queryForList(
      "SELECT p.id, p.user_id, p.category_id, p.city_id, p.business_name, p.available_now, p.latitude AS plat, p.longitude AS plng, p.service_radius_km, c.eta_minutes FROM providers p JOIN categories c ON c.id=p.category_id JOIN users pu ON pu.id=p.user_id AND pu.enabled=TRUE WHERE p.id=? AND p.status='APPROVED' AND p.deleted_at IS NULL", r.providerId());
    if (pr.isEmpty()) throw new IllegalArgumentException("Provider not found or not approved");
    Map<String, Object> p = pr.get(0);
    if (((Number) p.get("user_id")).longValue() == customerId) throw new IllegalArgumentException("You cannot book your own service.");
    if (r.serviceAddress() == null || r.serviceAddress().isBlank()) throw new IllegalArgumentException("Service address is required");
    Integer open = db.queryForObject("SELECT COUNT(*) FROM bookings WHERE customer_id=? AND provider_id=? AND status IN ('REQUESTED','ACCEPTED','ON_THE_WAY','IN_PROGRESS')", Integer.class, customerId, r.providerId());
    if (open != null && open >= 2) throw new IllegalArgumentException("You already have active bookings with this provider.");

    // ---- confirmed destination: validated again here, never trusted from the client ----
    if (!AddressRules.validCoordinates(r.latitude(), r.longitude())) throw new IllegalArgumentException("Invalid coordinates");
    if (r.latitude() != null) {
      if (!areas.nearestCity(r.latitude(), r.longitude()).covered()) throw new IllegalArgumentException("Dialoo is not available at this location yet.");
      // Optional stricter rule, OFF by default (admin setting). When on, the destination must be inside the partner's own service radius.
      if (settings.getInt("BOOKING_ENFORCE_PROVIDER_RADIUS", 0) == 1 && p.get("plat") != null && p.get("plng") != null && p.get("service_radius_km") != null) {
        double km = com.narayanix.dialoo.tracking.RouteMath.haversine(r.latitude(), r.longitude(), ((Number) p.get("plat")).doubleValue(), ((Number) p.get("plng")).doubleValue()) / 1000.0;
        if (km > ((Number) p.get("service_radius_km")).doubleValue()) throw new IllegalArgumentException("This Dialoo Partner does not serve that location. Please choose another partner or address.");
      }
    }
    if (r.pincode() != null && !r.pincode().isBlank() && !AddressRules.validPincode(r.pincode())) throw new IllegalArgumentException("Enter a valid 6-digit PIN code.");

    PricingService.Quote q = pricing.quote(r.providerId(), r.serviceId(), customerId, r.couponCode(), requestedMinutes, requestedQuantity,r.latitude(),r.longitude(),true);
    var basis = q.basis();
    var inspection = q.inspection();
    if (r.quoteToken() != null || q.location()!=null || (basis != null && !"FIXED_PRICE".equals(basis.type()))) {
      validateQuote(r, customerId, q);
    }
    Map<String, Object> cu = db.queryForMap("SELECT full_name, phone FROM users WHERE id=?", customerId);
    String urgency = "URGENT".equalsIgnoreCase(r.urgency()) ? "URGENT" : "NORMAL";
    int expiry = settings.getInt("REQUEST_EXPIRY_MINUTES", 30);
    String startCode = String.format("%04d", random.nextInt(10000));
    String tempCode = "T" + Long.toHexString(random.nextLong()).toUpperCase();
    Timestamp scheduled = parseDate(r.scheduledAt());
    Long serviceId = r.serviceId();
    // A partner may work in several categories: the booking belongs to the booked service's category (general visits to the primary one).
    long categoryId = serviceId == null ? ((Number) p.get("category_id")).longValue()
        : db.queryForList("SELECT category_id FROM services WHERE id=?", Long.class, serviceId).stream().findFirst()
            .orElseThrow(() -> new IllegalArgumentException("This service is no longer available from this provider. Please choose another service."));
    // Booking for someone else: the recipient's name and number live only on this booking; the customer's profile is never touched.
    String contactName = blank(r.contactName()) ? (String) cu.get("full_name") : r.contactName().trim();
    String contactPhone = blank(r.contactPhone()) ? (String) cu.get("phone") : r.contactPhone().trim();
    if (r.forSomeoneElse()) {
      if (blank(r.contactName())) throw new IllegalArgumentException("Enter the name of the person receiving the service.");
      contactPhone = AddressRules.normalizeMobile(r.contactPhone());
      if (contactPhone == null) throw new IllegalArgumentException("Enter a valid 10-digit mobile number for the person receiving the service.");
    } else if (!blank(r.contactPhone()) && AddressRules.normalizeMobile(r.contactPhone()) != null) contactPhone = AddressRules.normalizeMobile(r.contactPhone());   // legacy free-form numbers are still accepted as typed
    Long sourceAddressId = r.sourceAddressId();
    if (sourceAddressId != null && db.queryForList("SELECT id FROM customer_addresses WHERE id=? AND user_id=?", Long.class, sourceAddressId, customerId).isEmpty()) sourceAddressId = null;

    // The snapshot below is the booking's own, immutable copy of the destination. Editing or deleting a saved address later cannot change it,
    // and the partner journey (TrackingSessionService) reads latitude/longitude from here - never from the customer's live GPS.
    java.util.List<Object> args = new java.util.ArrayList<>(java.util.Arrays.asList(
      tempCode, customerId, r.providerId(), categoryId, serviceId, p.get("city_id"), r.serviceAddress().trim(), r.description(), scheduled, urgency,
      r.latitude(), r.longitude(), contactName, contactPhone, startCode, p.get("eta_minutes"), q.visitFee(), q.serviceAmount(), q.taxAmount(), q.discount(), q.total(), q.total(), q.couponCode(), expiry,
      AddressRules.clean(r.label(), 40), AddressRules.clean(r.landmark(), 120), AddressRules.clean(r.locality(), 120), AddressRules.clean(r.city(), 100), AddressRules.clean(r.district(), 80),
      AddressRules.clean(r.state(), 80), AddressRules.clean(r.pincode(), 10), AddressRules.cleanInstructions(r.partnerInstructions(), 300), r.forSomeoneElse(), sourceAddressId));
    long id = sql.insert(
      "INSERT INTO bookings(booking_code,customer_id,provider_id,category_id,service_id,city_id,service_address,description,scheduled_at,urgency,latitude,longitude,contact_name,contact_phone,start_code,eta_minutes,visit_fee,service_amount,tax_amount,discount_amount,total_amount,quoted_amount,coupon_code,expires_at," +
      "service_label,service_landmark,service_locality,service_city,service_district,service_state,service_pincode,partner_instructions,booked_for_other,source_address_id) " +
      "VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,DATE_ADD(UTC_TIMESTAMP(), INTERVAL ? MINUTE),?,?,?,?,?,?,?,?,?,?)", args.toArray());
    db.update("""
      INSERT INTO booking_price_snapshots
        (booking_id, provider_id, service_id, service_name, labour_amount, travel_amount, tax_amount, discount_amount, original_total, offer_version, policy_version, pricing_type, unit_rate, billable_minutes, unit_label, billable_units, inspection_fee_policy, inspection_scope_en, inspection_scope_hi, inspection_excluded_en, inspection_excluded_hi, billing_increment_minutes, location_policy_id, policy_city_id, tax_mode, tax_percent, tax_eligibility_id, pricing_model, partner_visit_charge)
      SELECT b.id, b.provider_id, b.service_id, s.name, b.service_amount, b.visit_fee, b.tax_amount, b.discount_amount, b.total_amount, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ps.pricing_model, ps.visit_charge
      FROM bookings b LEFT JOIN services s ON s.id=b.service_id LEFT JOIN provider_services ps ON ps.provider_id=b.provider_id AND ps.service_id=b.service_id WHERE b.id=?
      """, q.offerVersion(), q.policyVersion(), basis == null ? null : basis.type(),
      basis == null ? null : basis.rate(), basis == null ? null : basis.minutes(),
      basis == null ? null : basis.unit(), basis == null ? null : basis.quantity(),
      inspection == null ? null : inspection.feePolicy(),inspection == null ? null : inspection.includedEn(),
      inspection == null ? null : inspection.includedHi(),inspection == null ? null : inspection.excludedEn(),
      inspection == null ? null : inspection.excludedHi(), basis == null ? null : basis.incrementMinutes(),q.location()==null?null:q.location().id(),q.location()==null?null:q.location().cityId(),q.appliedTax()==null?null:q.appliedTax().mode(),q.appliedTax()==null?null:q.appliedTax().percent(),q.appliedTax()==null?null:q.appliedTax().eligibilityId(),id);
    String code = "DLB" + String.format("%07d", id);
    db.update("UPDATE bookings SET booking_code=? WHERE id=?", code, id);
    db.update("INSERT INTO booking_status_history(booking_id,from_status,to_status,changed_by,actor_role,reason) VALUES(?,NULL,'REQUESTED',?,'CUSTOMER','Booking placed')", id, customerId);

    if (q.couponCode() != null) {
      long couponId = db.queryForObject("SELECT id FROM coupons WHERE code=?", Long.class, q.couponCode());
      db.update("INSERT INTO coupon_redemptions(coupon_id,user_id,booking_id,discount_amount) VALUES(?,?,?,?)", couponId, customerId, id, q.discount());
      db.update("UPDATE coupons SET used_count=used_count+1 WHERE id=?", couponId);
    }

    String who = (String) cu.get("full_name"); String biz = (String) p.get("business_name");
    String amt = "₹" + q.total().stripTrailingZeros().toPlainString();
    notify.bookingEvent(id, "BOOKING_REQUESTED", "Your booking " + code + " was sent to " + biz + ". We will tell you as soon as they respond.",
      "New request " + code + " from " + who + " at " + r.serviceAddress().trim() + " (" + amt + "). Please accept or reject quickly.",
      "New booking " + code + ": " + who + " booked " + biz + " (" + amt + ", " + urgency.toLowerCase(Locale.ROOT) + ").",
      "New booking request");
    return detailFor(id);
  }

  void validateQuote(CreateRequest request, long customerId, PricingService.Quote quote) {
    try {
      if (request.quoteToken() == null) throw new IllegalArgumentException("Missing quote");
      var claims = jwt.parse(request.quoteToken());
      String subject = PricingService.quoteSubject(customerId, request.providerId(), request.serviceId(), quote);
      if (PricingService.QUOTE_TYPE.equals(claims.get("typ")) && subject.equals(claims.getSubject())) return;
    } catch (io.jsonwebtoken.JwtException | IllegalArgumentException ignored) {
      // Expired and invalid proofs use the same recoverable checkout error.
    }
    throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.CONFLICT,
      "The quote expired or changed. Review the refreshed price before booking.");
  }

  static void validateFinalAmount(BigDecimal supplied, BigDecimal authorized) {
    if (supplied != null && supplied.compareTo(authorized) != 0) {
      throw new IllegalArgumentException("The final amount must match the agreed booking total.");
    }
  }

  @Transactional
  public Map<String, Object> transition(long bookingId, long actorUserId, String actorRole, String to, String reason, String startCode, BigDecimal finalAmount) {
    List<Map<String, Object>> rows = db.queryForList("""
      SELECT b.*, p.user_id AS provider_user_id, p.business_name, s.pricing_type AS snapshot_pricing_type,
        (SELECT q.status FROM inspection_quotations q WHERE q.booking_id=b.id AND q.submitted_at IS NOT NULL ORDER BY (q.status='APPROVED') DESC, revision DESC LIMIT 1)
          AS inspection_quote_status
      FROM bookings b JOIN providers p ON p.id=b.provider_id
      LEFT JOIN booking_price_snapshots s ON s.booking_id=b.id WHERE b.id=? FOR UPDATE
      """,bookingId);
    if (rows.isEmpty()) throw new IllegalArgumentException("Booking not found or access denied");
    Map<String, Object> b = rows.get(0);
    String from = (String) b.get("status");
    long customerId = ((Number) b.get("customer_id")).longValue();
    long providerUserId = ((Number) b.get("provider_user_id")).longValue();
    boolean isStaff = actorRole.equals("ADMIN") || actorRole.equals("SUPER_ADMIN") || actorRole.equals("SUPPORT");
    boolean isCustomer = actorUserId == customerId, isProvider = actorUserId == providerUserId;
    if (!isCustomer && !isProvider && !isStaff) throw new IllegalArgumentException("Booking not found or access denied");
    to = to.toUpperCase(Locale.ROOT);
    boolean inspection = "INSPECTION_QUOTE".equals(b.get("snapshot_pricing_type"));
    boolean completeInspection = inspection && "ON_THE_WAY".equals(from) && "COMPLETED".equals(to)
        && "REJECTED".equals(b.get("inspection_quote_status"));
    if (!completeInspection && !NEXT.getOrDefault(from, Set.of()).contains(to)) throw new IllegalArgumentException("Cannot change booking from " + from + " to " + to);
    if (to.equals("EXPIRED")) throw new IllegalArgumentException("Expiry is automatic.");
    if (to.equals("CANCELLED")) { if (!isCustomer && !isStaff && !isProvider) throw new IllegalArgumentException("You are not allowed to make this change"); }
    else if (!isProvider) throw new IllegalArgumentException("Only the provider can make this change");
    if (to.equals("CANCELLED") && isProvider && from.equals("REQUESTED")) throw new IllegalArgumentException("Use Reject for a new request.");
    if (to.equals("COMPLETED")) validateFinalAmount(finalAmount, (BigDecimal) b.get("total_amount"));
    if (to.equals("IN_PROGRESS") && inspection && !"APPROVED".equals(b.get("inspection_quote_status"))) {
      throw new IllegalArgumentException("The customer must approve the repair quotation before work starts.");
    }
    if (to.equals("IN_PROGRESS") || completeInspection) {
      if (startCode == null || !startCode.equals(b.get("start_code"))) throw new IllegalArgumentException("Wrong start code. Ask the customer for the 4-digit code shown in their app.");
    }
    if (to.equals("IN_PROGRESS")) requireEvidence(bookingId, "BEFORE");
    if (to.equals("COMPLETED") && !completeInspection) requireEvidence(bookingId, "AFTER");
    if ((to.equals("CANCELLED") || to.equals("REJECTED")) && blank(reason) && isStaff) throw new IllegalArgumentException("Please give a reason.");

    String stamp = switch (to) {
      case "ACCEPTED" -> ", accepted_at=UTC_TIMESTAMP()";
      case "IN_PROGRESS" -> ", started_at=UTC_TIMESTAMP()";
      case "COMPLETED" -> ", completed_at=UTC_TIMESTAMP()";
      case "CANCELLED", "REJECTED" -> ", cancelled_at=UTC_TIMESTAMP(), cancelled_by=" + actorUserId + ", cancel_reason=?";
      default -> "";
    };
    List<Object> args = new ArrayList<>(); args.add(to);
    if (to.equals("CANCELLED") || to.equals("REJECTED")) args.add(blank(reason) ? null : reason.trim());
    args.add(bookingId); args.add(from); args.add(b.get("version"));
    int n = db.update("UPDATE bookings SET status=?" + stamp + ", version=version+1 WHERE id=? AND status=? AND version=?", args.toArray());
    if (n == 0) throw new IllegalArgumentException("This booking was just updated by someone else. Please refresh and try again.");
    db.update("INSERT INTO booking_status_history(booking_id,from_status,to_status,changed_by,actor_role,reason) VALUES(?,?,?,?,?,?)", bookingId, from, to, actorUserId, actorRole, blank(reason) ? null : reason.trim());

    // Journey lifecycle follows the booking status. ON_THE_WAY creates (or resumes) the tracking session; any other status ends it,
    // deletes the stored position and tells subscribers (cancelled / started / completed / reassigned ...). Both calls are idempotent.
    if (to.equals("ON_THE_WAY")) journeys.start(bookingId);
    else journeys.end(bookingId, switch (to) { case "IN_PROGRESS" -> "SERVICE_STARTED"; case "COMPLETED" -> "COMPLETED"; case "CANCELLED", "REJECTED" -> "CANCELLED"; default -> "BOOKING_" + to; });
    String code = (String) b.get("booking_code"); String biz = (String) b.get("business_name");
    if (completeInspection) {
      db.update("UPDATE inspection_quotations SET status='WITHDRAWN',decided_at=UTC_TIMESTAMP(),decided_by=? WHERE booking_id=? AND status='DRAFT'",
          actorUserId,bookingId);
    }
    if (to.equals("COMPLETED")) completeSideEffects(bookingId, ((Number) b.get("provider_id")).longValue());

    String[] m = messages(to, code, biz, reason);
    notify.bookingEvent(bookingId, "BOOKING_" + to, m[0], m[1], m[2], m[3]);
    return detailFor(bookingId);
  }

  private void requireEvidence(long bookingId, String purpose) {
    String requirement = switch (purpose) {
      case "BEFORE" -> "CASE s.before_photo_policy WHEN 'REQUIRED' THEN TRUE WHEN 'OPTIONAL' THEN FALSE ELSE c.before_photo_required END";
      case "AFTER" -> "CASE s.after_photo_policy WHEN 'REQUIRED' THEN TRUE WHEN 'OPTIONAL' THEN FALSE ELSE c.after_photo_required END";
      default -> throw new IllegalArgumentException("Invalid evidence stage.");
    };
    Integer missing = db.queryForObject("""
        SELECT COUNT(*) FROM bookings b JOIN categories c ON c.id=b.category_id
        LEFT JOIN services s ON s.id=b.service_id
        WHERE b.id=? AND (
        """ + requirement + """
        ) AND NOT EXISTS (
          SELECT 1 FROM booking_photos bp
          WHERE bp.booking_id=b.id AND bp.purpose=? AND bp.state='READY'
        )
        """, Integer.class, bookingId, purpose);
    if (missing != null && missing > 0) {
      throw new IllegalArgumentException(purpose.equals("BEFORE")
          ? "Add a before-work photo before starting the job."
          : "Add an after-work photo before completing the job.");
    }
  }

  private String[] messages(String to, String code, String biz, String reason) {
    String why = blank(reason) ? "" : " Reason: " + reason.trim();
    return switch (to) {
      case "ACCEPTED" -> new String[]{biz + " accepted your booking " + code + ". Keep your start code ready.", "You accepted booking " + code + ".", biz + " accepted booking " + code + ".", "Booking accepted"};
      case "REJECTED" -> new String[]{biz + " could not take booking " + code + "." + why + " Please try another provider.", "You rejected booking " + code + ".", biz + " rejected booking " + code + "." + why, "Booking rejected"};
      case "CANCELLED" -> new String[]{"Booking " + code + " was cancelled." + why, "Booking " + code + " was cancelled." + why, "Booking " + code + " (" + biz + ") was cancelled." + why, "Booking cancelled"};
      case "ON_THE_WAY" -> new String[]{biz + " is on the way for booking " + code + ".", "You are marked on the way for " + code + ".", biz + " is on the way for " + code + ".", "Provider on the way"};
      case "IN_PROGRESS" -> new String[]{"Work started for booking " + code + ".", "Work started for " + code + ".", "Work started for " + code + " (" + biz + ").", "Work started"};
      case "COMPLETED" -> new String[]{"Booking " + code + " is complete. Please rate " + biz + ".", "Booking " + code + " completed. Collect payment if due.", "Booking " + code + " completed by " + biz + ".", "Service completed"};
      default -> new String[]{"Booking " + code + " updated.", "Booking " + code + " updated.", "Booking " + code + " updated.", "Booking update"};
    };
  }

  private void completeSideEffects(long bookingId, long providerId) {
    db.update("""
      UPDATE booking_additional_work SET status='EXPIRED',decided_at=UTC_TIMESTAMP()
      WHERE booking_id=? AND status='PENDING'
      """, bookingId);
    db.update("UPDATE providers SET completed_jobs_count=completed_jobs_count+1 WHERE id=?", providerId);
    db.update("UPDATE bookings SET final_amount=total_amount WHERE id=?", bookingId);
    db.update("INSERT IGNORE INTO invoices(booking_id,invoice_number,labour_amount,material_amount,travel_amount,tax_amount,discount_amount,total_amount) " +
      """
      SELECT b.id, CONCAT('INV-', b.booking_code),
        b.service_amount + COALESCE(w.labour, 0), COALESCE(w.material, 0) + COALESCE((SELECT SUM(q.materials) FROM inspection_quotations q
          WHERE q.booking_id=b.id AND q.status='APPROVED'),0),
        b.visit_fee + COALESCE(w.travel,0), b.tax_amount, b.discount_amount + COALESCE(w.reduction,0), COALESCE(b.final_amount,b.total_amount)
      FROM bookings b LEFT JOIN (
        SELECT r.booking_id, SUM(CASE WHEN i.kind='LABOUR' THEN COALESCE(i.net_amount,i.amount) ELSE 0 END) labour,
          SUM(CASE WHEN i.kind='MATERIAL' THEN COALESCE(i.net_amount,i.amount) ELSE 0 END) material,
          SUM(CASE WHEN i.kind='TRAVEL' THEN COALESCE(i.net_amount,i.amount) ELSE 0 END) travel,
          SUM(CASE WHEN i.kind='DISCOUNT' THEN -i.amount ELSE 0 END) reduction
        FROM booking_additional_work r JOIN booking_additional_work_items i ON i.work_id=r.id
        WHERE r.booking_id=? AND r.status='APPROVED' GROUP BY r.booking_id
      ) w ON w.booking_id=b.id WHERE b.id=?
      """, bookingId, bookingId);
  }

  @Transactional
  public Map<String, Object> markPaid(long bookingId, long providerUserId) {
    return markPaid(bookingId,providerUserId,null);
  }

  @Transactional
  public Map<String, Object> markPaid(long bookingId, long providerUserId, String method) {
    if (method != null && !Set.of("CASH","UPI","BANK_TRANSFER","OTHER").contains(method)) {
      throw new IllegalArgumentException("Unsupported recorded payment method.");
    }
    int n = db.update("UPDATE bookings b JOIN providers p ON p.id=b.provider_id SET b.payment_status='PAID', b.payment_verification='PARTNER_RECORDED',b.recorded_payment_method=? WHERE b.id=? AND p.user_id=? AND b.status='COMPLETED' AND b.payment_status<>'PAID'", method, bookingId, providerUserId);
    if (n == 0) throw new IllegalArgumentException("Only completed, unpaid bookings can be marked paid.");
    db.update("UPDATE invoices SET payment_status='PAID' WHERE booking_id=?", bookingId);
    String code = db.queryForObject("SELECT booking_code FROM bookings WHERE id=?", String.class, bookingId);
    notify.bookingEvent(bookingId, "BOOKING_PAID", "Payment for " + code + " recorded. Thank you!", "Payment recorded for " + code + ".", "Payment received for " + code + ".", "Payment received");
    return detailFor(bookingId);
  }

  /** Called by the scheduler: unanswered requests expire so customers are never left waiting. */
  @Transactional
  public int expireStale() {
    List<Map<String, Object>> stale = db.queryForList("SELECT id, version FROM bookings WHERE status='REQUESTED' AND expires_at IS NOT NULL AND expires_at<UTC_TIMESTAMP() LIMIT 100");
    int count = 0;
    for (Map<String, Object> s : stale) {
      long id = ((Number) s.get("id")).longValue();
      int n = db.update("UPDATE bookings SET status='EXPIRED', cancelled_at=UTC_TIMESTAMP(), cancel_reason='No response from provider', version=version+1 WHERE id=? AND status='REQUESTED' AND version=?", id, s.get("version"));
      if (n == 0) continue;
      count++;
      Long sys = db.queryForList("SELECT customer_id FROM bookings WHERE id=?", Long.class, id).get(0);
      db.update("INSERT INTO booking_status_history(booking_id,from_status,to_status,changed_by,actor_role,reason) VALUES(?,'REQUESTED','EXPIRED',?,'SYSTEM','No response from provider')", id, sys);
      String code = db.queryForObject("SELECT booking_code FROM bookings WHERE id=?", String.class, id);
      notify.bookingEvent(id, "BOOKING_EXPIRED", "Booking " + code + " expired because the provider did not respond. Please try another provider.", "Request " + code + " expired - you did not respond in time.", "Booking " + code + " expired with no provider response.", "Booking expired");
    }
    return count;
  }

  public Map<String, Object> detailFor(long bookingId) {
    Map<String, Object> b = db.queryForMap(
      "SELECT b.*, p.business_name, p.public_id AS provider_public_id, p.avatar_emoji, p.avatar_index, p.average_rating, pu.phone AS provider_phone, pu.full_name AS provider_name, c.name AS category, c.name_hi AS category_hi, c.icon AS category_icon, COALESCE(bps.service_name,s.name) AS service_name, CASE WHEN bps.service_name IS NULL OR bps.service_name=s.name THEN s.name_hi END AS service_name_hi, bps.pricing_type AS snapshot_pricing_type, CASE WHEN b.status='COMPLETED' AND b.started_at IS NULL AND bps.pricing_type='INSPECTION_QUOTE' THEN 1 ELSE 0 END AS inspection_only_completed, (SELECT COUNT(*) FROM inspection_quotations iq WHERE iq.booking_id=b.id AND iq.status='APPROVED') AS inspection_repair_approved, CASE WHEN bps.booking_id IS NULL THEN 'LEGACY' ELSE 'SNAPSHOT' END AS pricing_source, " +
      "(SELECT COUNT(*) FROM reviews r WHERE r.booking_id=b.id) AS reviewed " +
      "FROM bookings b JOIN providers p ON p.id=b.provider_id JOIN users pu ON pu.id=p.user_id JOIN categories c ON c.id=b.category_id LEFT JOIN services s ON s.id=b.service_id LEFT JOIN booking_price_snapshots bps ON bps.booking_id=b.id WHERE b.id=?", bookingId);
    var detail = new java.util.LinkedHashMap<>(b);
    detail.remove("submission_key");
    detail.remove("submission_payload");
    return detail;
  }

  public List<Map<String, Object>> timeline(long bookingId) {
    return db.queryForList("SELECT h.from_status, h.to_status, h.actor_role, h.reason, h.created_at FROM booking_status_history h WHERE h.booking_id=? ORDER BY h.id", bookingId);
  }

  private static Timestamp parseDate(String s) {
    if (s == null || s.isBlank()) return null;
    try { return Timestamp.valueOf(LocalDateTime.parse(s)); }
    catch (Exception e) { throw new IllegalArgumentException("scheduledAt must use ISO local date-time, e.g. 2026-11-01T10:00:00"); }
  }
  private static boolean blank(String s) { return s == null || s.isBlank(); }
}
