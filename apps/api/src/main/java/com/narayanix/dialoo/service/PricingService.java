package com.narayanix.dialoo.service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/** Price breakdown + coupon rules, shared by the checkout preview and the real booking so both always agree. */
@Service
public class PricingService {
  public record Quote(BigDecimal serviceAmount, BigDecimal visitFee, BigDecimal taxAmount, BigDecimal discount, BigDecimal total, String couponCode, String couponMessage, Long offerVersion, Long policyVersion, Basis basis, InspectionPolicy inspection, LocationPolicy location, AppliedTax appliedTax, Long locationExceptionId) {
    public Quote(BigDecimal serviceAmount, BigDecimal visitFee, BigDecimal taxAmount, BigDecimal discount,
        BigDecimal total, String couponCode, String couponMessage, Long offerVersion, Long policyVersion,
        Basis basis, InspectionPolicy inspection, LocationPolicy location, AppliedTax appliedTax) {
      this(serviceAmount,visitFee,taxAmount,discount,total,couponCode,couponMessage,
          offerVersion,policyVersion,basis,inspection,location,appliedTax,null);
    }

    public Quote(BigDecimal serviceAmount, BigDecimal visitFee, BigDecimal taxAmount, BigDecimal discount,
        BigDecimal total, String couponCode, String couponMessage, Long offerVersion, Long policyVersion) {
      this(serviceAmount,visitFee,taxAmount,discount,total,couponCode,couponMessage,offerVersion,policyVersion,null,null,null,null,null);
    }
  }

  public record AppliedTax(String mode, BigDecimal percent, long eligibilityId) {}

  public record LocationPolicy(long id, Long cityId, String scope, BigDecimal minimum, BigDecimal recommended,
      BigDecimal maximum, BigDecimal travel, boolean materialsIncluded, String includedEn, String includedHi,
      String excludedEn, String excludedHi, String taxMode, BigDecimal taxPercent) {
    public LocationPolicy(long id,Long cityId,String scope,BigDecimal minimum,BigDecimal recommended,BigDecimal maximum,
        BigDecimal travel,boolean materialsIncluded,String includedEn,String includedHi,String excludedEn,String excludedHi) {
      this(id,cityId,scope,minimum,recommended,maximum,travel,materialsIncluded,includedEn,includedHi,excludedEn,excludedHi,"NONE",null);
    }
  }

  public record InspectionPolicy(String feePolicy, String includedEn, String includedHi, String excludedEn, String excludedHi) {}

  public record Basis(String type, BigDecimal rate, Integer minutes, String unit, BigDecimal quantity, Integer incrementMinutes) {
    public Basis(String type, BigDecimal rate, Integer minutes, String unit, BigDecimal quantity) {
      this(type,rate,minutes,unit,quantity,null);
    }
  }
  private static final BigDecimal MAX_AMOUNT = new BigDecimal("99999999.99");

  public static final String QUOTE_TYPE = "booking_quote";
  public static final int QUOTE_SECONDS = 300;

  public static String quoteSubject(long customerId, long providerId, Long serviceId, Quote quote) {
    String subject = String.join(":", Long.toString(customerId), Long.toString(providerId),
      String.valueOf(serviceId), String.valueOf(quote.couponCode()),
      quote.serviceAmount().stripTrailingZeros().toPlainString(),
      quote.visitFee().stripTrailingZeros().toPlainString(),
      quote.taxAmount().stripTrailingZeros().toPlainString(),
      quote.discount().stripTrailingZeros().toPlainString(),
      quote.total().stripTrailingZeros().toPlainString(), String.valueOf(quote.offerVersion()), String.valueOf(quote.policyVersion()));
    if (quote.location() != null) subject += ":loc:" + quote.location().id() + ":" + quote.location().cityId();
    if (quote.appliedTax()!=null) subject += ":tax:" + quote.appliedTax().eligibilityId() + ":" + quote.appliedTax().mode() + ":" + quote.appliedTax().percent();
    if (quote.locationExceptionId()!=null) subject += ":exception:" + quote.locationExceptionId();
    Basis basis = quote.basis();
    if (basis == null || "FIXED_PRICE".equals(basis.type())) return subject;
    return subject + ":" + basis.type() + ":" + basis.rate().stripTrailingZeros().toPlainString()
        + ":" + basis.minutes() + ":" + basis.unit() + ":" + basis.quantity() + (quote.inspection() == null ? "" : ":" + quote.inspection().feePolicy());
  }

  /** visitCharge is the partner's own visit charge for this offer (0 when none). */
  record OfferRate(BigDecimal price, long offerVersion, long policyVersion, Basis basis, InspectionPolicy inspection, BigDecimal visitCharge) {
    OfferRate(BigDecimal price, long offerVersion, long policyVersion, Basis basis, InspectionPolicy inspection) {
      this(price,offerVersion,policyVersion,basis,inspection,BigDecimal.ZERO);
    }
    OfferRate(BigDecimal price, long offerVersion, long policyVersion) {
      this(price,offerVersion,policyVersion,new Basis("FIXED_PRICE",price,null,null,null),null);
    }
  }

  static Basis basis(String type, BigDecimal rate, int estimate, int minimum, int increment,
      String unit, BigDecimal quantity) {
    return switch (type) {
      case "FIXED_PRICE", "INSPECTION_QUOTE" -> new Basis(type,rate,null,null,null);
      case "HOURLY" -> {
        if (estimate < 1 || minimum < 1 || increment < 1) throw new IllegalArgumentException("Invalid hourly policy.");
        int minutes = ((Math.max(estimate,minimum) + increment - 1) / increment) * increment;
        if (minutes > 10080) throw new IllegalArgumentException("Hourly booking exceeds the duration limit.");
        yield new Basis(type,rate,minutes,null,null,increment);
      }
      case "UNIT_BASED" -> {
        if (unit == null || unit.isBlank() || quantity == null || quantity.signum() <= 0) {
          throw new IllegalArgumentException("Invalid quantity policy.");
        }
        yield new Basis(type,rate,null,unit,quantity);
      }
      default -> throw new IllegalArgumentException("Unsupported pricing type.");
    };
  }

  private static BigDecimal unitQuantity(BigDecimal minimum, BigDecimal requested) {
    return requested == null || minimum == null ? minimum : minimum.max(requested).setScale(2);
  }

  static BigDecimal amount(Basis basis) {
    BigDecimal amount = switch (basis.type()) {
      case "HOURLY" -> basis.rate().multiply(BigDecimal.valueOf(basis.minutes()))
          .divide(BigDecimal.valueOf(60),2,RoundingMode.HALF_UP);
      case "UNIT_BASED" -> basis.rate().multiply(basis.quantity()).setScale(2,RoundingMode.HALF_UP);
      default -> basis.rate();
    };
    if (amount.compareTo(MAX_AMOUNT) > 0) throw new IllegalArgumentException("The estimate exceeds the booking amount limit.");
    return amount;
  }

  private final JdbcTemplate db; private final SettingsService settings;
  private final ServiceAreaService areas;

  @org.springframework.beans.factory.annotation.Autowired
  public PricingService(JdbcTemplate db, SettingsService settings, ServiceAreaService areas) {
    this.db=db;
    this.settings=settings;
    this.areas=areas;
  }
  public PricingService(JdbcTemplate db, SettingsService settings) { this(db,settings,new ServiceAreaService(db)); }

  public Quote quote(long providerId, Long serviceId, long customerId, String couponCode) {
    return quote(providerId, serviceId, customerId, couponCode, null, null);
  }

  public Quote quote(long providerId, Long serviceId, long customerId, String couponCode,
      Integer requestedMinutes, BigDecimal requestedQuantity) {
    return calculate(providerId,serviceId,customerId,couponCode,requestedMinutes,requestedQuantity,null);
  }

  public Quote quote(long providerId, Long serviceId, long customerId, String couponCode,
      Integer requestedMinutes, BigDecimal requestedQuantity, Double latitude, Double longitude, boolean confirmation) {
    if (!AddressRules.validCoordinates(latitude,longitude)) throw new IllegalArgumentException("Invalid pricing location.");
    Long cityId=null;
    if (latitude!=null) {
      var city=areas.nearestCity(latitude,longitude);
      if (!city.covered()) throw new IllegalArgumentException("The selected pin is outside the service area.");
      cityId=city.cityId();
    }
    if (confirmation && cityId==null && serviceId!=null &&
        !db.queryForList("""
          SELECT id FROM service_location_price_policies WHERE service_id=? AND scope<>'GLOBAL'
            AND effective_from<=UTC_TIMESTAMP() AND (effective_until IS NULL OR effective_until>UTC_TIMESTAMP()) LIMIT 1
          """,Long.class,serviceId).isEmpty()) {
      throw new IllegalArgumentException("Confirm a service pin before booking this service.");
    }
    var policy=serviceId==null ? null : locationPolicy(serviceId,cityId,latitude,longitude);
    return calculate(providerId,serviceId,customerId,couponCode,requestedMinutes,requestedQuantity,policy);
  }

  public LocationPolicy discoveryPolicy(long serviceId,ServiceAreaService.Area area,Double lat,Double lng) {
    return locationPolicy(serviceId,area==null?null:area.cityId(),lat,lng);
  }

  private LocationPolicy locationPolicy(long serviceId, Long cityId, Double latitude, Double longitude) {
    var matches=db.query("""
      SELECT lp.* FROM service_location_price_policies lp
      LEFT JOIN cities a ON a.id=lp.anchor_city_id
      LEFT JOIN districts ad ON ad.id=a.district_id
      LEFT JOIN cities destination ON destination.id=?
      LEFT JOIN districts dd ON dd.id=destination.district_id
      WHERE lp.service_id=? AND lp.effective_from<=UTC_TIMESTAMP()
        AND (lp.effective_until IS NULL OR lp.effective_until>UTC_TIMESTAMP())
        AND (lp.scope='GLOBAL' OR (a.is_active=TRUE AND (
          (lp.scope='STATE' AND ad.state_id=dd.state_id)
          OR (lp.scope='DISTRICT' AND a.district_id=destination.district_id)
          OR (lp.scope='CITY' AND a.id=destination.id)
          OR (lp.scope='AREA' AND a.id=destination.id AND
              ST_Distance_Sphere(POINT(IF(?=-180,180,COALESCE(?,0)),COALESCE(?,0)),POINT(IF(lp.center_lng=-180,180,lp.center_lng),lp.center_lat))<=lp.radius_km*1000)
        )))
      ORDER BY FIELD(lp.scope,'AREA','CITY','DISTRICT','STATE','GLOBAL'),lp.effective_from DESC,lp.id DESC LIMIT 1
      """,(row,index)->new LocationPolicy(row.getLong("id"),cityId,row.getString("scope"),row.getBigDecimal("minimum_rate"),
        row.getBigDecimal("recommended_rate"),row.getBigDecimal("maximum_rate"),row.getBigDecimal("travel_charge"),
        row.getBoolean("materials_included"),row.getString("included_en"),row.getString("included_hi"),
        row.getString("excluded_en"),row.getString("excluded_hi"),row.getString("tax_mode"),row.getBigDecimal("tax_percent")),cityId,serviceId,longitude,longitude,latitude);
    return matches.isEmpty()?null:matches.getFirst();
  }

  /**
   * For each service, the same policy {@link #discoveryPolicy} would return, read in one query instead of one per service.
   * The match conditions and precedence are identical to {@link #locationPolicy}; services with no applicable policy are absent.
   */
  public java.util.Map<Long,LocationPolicy> discoveryPolicies(java.util.List<Long> serviceIds,ServiceAreaService.Area area,Double latitude,Double longitude) {
    var result=new java.util.HashMap<Long,LocationPolicy>();
    if (serviceIds.isEmpty()) return result;
    Long cityId=area==null?null:area.cityId();
    var args=new java.util.ArrayList<Object>();
    args.add(cityId); args.addAll(serviceIds); args.add(longitude); args.add(longitude); args.add(latitude);
    db.query("""
      SELECT ranked.* FROM (
        SELECT lp.*, ROW_NUMBER() OVER (PARTITION BY lp.service_id
          ORDER BY FIELD(lp.scope,'AREA','CITY','DISTRICT','STATE','GLOBAL'),lp.effective_from DESC,lp.id DESC) AS policy_rank
        FROM service_location_price_policies lp
        LEFT JOIN cities a ON a.id=lp.anchor_city_id
        LEFT JOIN districts ad ON ad.id=a.district_id
        LEFT JOIN cities destination ON destination.id=?
        LEFT JOIN districts dd ON dd.id=destination.district_id
        WHERE lp.service_id IN (%s) AND lp.effective_from<=UTC_TIMESTAMP()
          AND (lp.effective_until IS NULL OR lp.effective_until>UTC_TIMESTAMP())
          AND (lp.scope='GLOBAL' OR (a.is_active=TRUE AND (
            (lp.scope='STATE' AND ad.state_id=dd.state_id)
            OR (lp.scope='DISTRICT' AND a.district_id=destination.district_id)
            OR (lp.scope='CITY' AND a.id=destination.id)
            OR (lp.scope='AREA' AND a.id=destination.id AND
                ST_Distance_Sphere(POINT(IF(?=-180,180,COALESCE(?,0)),COALESCE(?,0)),POINT(IF(lp.center_lng=-180,180,lp.center_lng),lp.center_lat))<=lp.radius_km*1000)
          )))
      ) ranked WHERE ranked.policy_rank=1
      """.formatted(String.join(",",java.util.Collections.nCopies(serviceIds.size(),"?"))),
      (org.springframework.jdbc.core.RowCallbackHandler) row -> result.put(row.getLong("service_id"),new LocationPolicy(row.getLong("id"),cityId,
        row.getString("scope"),row.getBigDecimal("minimum_rate"),row.getBigDecimal("recommended_rate"),row.getBigDecimal("maximum_rate"),
        row.getBigDecimal("travel_charge"),row.getBoolean("materials_included"),row.getString("included_en"),row.getString("included_hi"),
        row.getString("excluded_en"),row.getString("excluded_hi"),row.getString("tax_mode"),row.getBigDecimal("tax_percent"))),
      args.toArray());
    return result;
  }

  static boolean withinLocationBounds(BigDecimal rate,LocationPolicy location) {
    return location==null || ((location.minimum()==null || rate.compareTo(location.minimum())>=0)
        && (location.maximum()==null || rate.compareTo(location.maximum())<=0));
  }

  private Quote calculate(long providerId, Long serviceId, long customerId, String couponCode,
      Integer requestedMinutes, BigDecimal requestedQuantity, LocationPolicy location) {
    if (requestedMinutes != null && (requestedMinutes <= 0 || requestedMinutes > 10080)) {
      throw new IllegalArgumentException("Requested duration must be between one minute and seven days.");
    }
    if (requestedQuantity != null && (requestedQuantity.signum() <= 0 ||
        requestedQuantity.stripTrailingZeros().scale() > 2 || requestedQuantity.compareTo(new BigDecimal("999999.99")) > 0)) {
      throw new IllegalArgumentException("Requested quantity must be positive with up to two decimal places.");
    }
    BigDecimal service;
    Basis basis = null;
    InspectionPolicy inspection = null;
    Long locationExceptionId=null;
    Long offerVersion = null;
    Long policyVersion = null;
    BigDecimal partnerVisit = BigDecimal.ZERO;
    if (serviceId == null) {
      service = db.queryForObject("SELECT price_from FROM providers WHERE id=?", BigDecimal.class, providerId);
    } else {
      var prices = db.query("""
        SELECT o.price,o.pricing_version,o.pricing_policy_version,o.visit_charge,s.pricing_type,s.estimated_billable_minutes,
               s.min_billable_minutes,s.billing_increment_minutes,s.unit_label,s.min_billable_units,s.inspection_fee_policy,s.inspection_scope_en,s.inspection_scope_hi,
               s.inspection_excluded_en,s.inspection_excluded_hi
        FROM v_bookable_service_offers o JOIN services s ON s.id=o.service_id
        WHERE o.provider_id=? AND o.service_id=?
        """, (row, index) -> new OfferRate(row.getBigDecimal("price"), row.getLong("pricing_version"),
          row.getLong("pricing_policy_version"), basis(row.getString("pricing_type"),row.getBigDecimal("price"),
            requestedMinutes == null ? row.getInt("estimated_billable_minutes") : requestedMinutes,
            row.getInt("min_billable_minutes"), row.getInt("billing_increment_minutes"),
            row.getString("unit_label"), unitQuantity(row.getBigDecimal("min_billable_units"),requestedQuantity)),
          "INSPECTION_QUOTE".equals(row.getString("pricing_type")) ? new InspectionPolicy(
            row.getString("inspection_fee_policy"),row.getString("inspection_scope_en"),row.getString("inspection_scope_hi"),
            row.getString("inspection_excluded_en"),row.getString("inspection_excluded_hi")) : null,
          row.getBigDecimal("visit_charge") == null ? BigDecimal.ZERO : row.getBigDecimal("visit_charge")), providerId, serviceId);
      if (prices.isEmpty()) throw new IllegalArgumentException("This service is no longer available from this provider. Please choose another service.");
      var offer = prices.getFirst();
      if (!withinLocationBounds(offer.price(),location)) {
        var exceptions=db.queryForList("""
          SELECT id FROM partner_price_exceptions
          WHERE provider_id=? AND service_id=? AND location_policy_id=? AND policy_version=?
            AND proposed_price=? AND status='APPROVED'
          """,Long.class,providerId,serviceId,location.id(),offer.policyVersion(),offer.price());
        if (exceptions.isEmpty()) throw new IllegalArgumentException("This Partner rate is outside the pricing limits for the selected service location.");
        locationExceptionId=exceptions.getFirst();
      }
      basis = offer.basis();
      inspection = offer.inspection();
      service = amount(basis);
      offerVersion = offer.offerVersion();
      policyVersion = offer.policyVersion();
      partnerVisit = offer.visitCharge() == null ? BigDecimal.ZERO : offer.visitCharge();
    }
    if ((requestedMinutes != null && (basis == null || !"HOURLY".equals(basis.type()))) ||
        (requestedQuantity != null && (basis == null || !"UNIT_BASED".equals(basis.type())))) {
      throw new IllegalArgumentException("Requested billing basis does not apply to this service.");
    }
    // Visit fee = the location's travel charge (Admin) + the partner's own visit charge for this offer.
    // The partner charge is part of the offer version, so a quote token cannot outlive a change to it.
    BigDecimal visit = (location == null || location.travel() == null ? BigDecimal.ZERO : location.travel()).add(partnerVisit);
    BigDecimal subtotal = service.add(visit);
    BigDecimal discount = BigDecimal.ZERO; String applied = null; String message = null;
    if (couponCode != null && !couponCode.isBlank()) {
      if (!settings.flag("COUPONS_ENABLED", true)) { message = "Coupons are currently disabled."; }
      else {
        String err = null;
        List<Map<String, Object>> rows = db.queryForList("SELECT * FROM coupons WHERE code=? AND is_active=TRUE AND valid_from<=UTC_TIMESTAMP() AND (valid_until IS NULL OR valid_until>UTC_TIMESTAMP())", couponCode.trim().toUpperCase());
        if (rows.isEmpty()) err = "Coupon is invalid or expired.";
        else {
          Map<String, Object> c = rows.get(0); long couponId = ((Number) c.get("id")).longValue();
          if (subtotal.compareTo((BigDecimal) c.get("min_order")) < 0) err = "Add more to use this coupon (minimum ₹" + ((BigDecimal) c.get("min_order")).stripTrailingZeros().toPlainString() + ").";
          else if (c.get("usage_limit") != null && ((Number) c.get("used_count")).intValue() >= ((Number) c.get("usage_limit")).intValue()) err = "Coupon usage limit reached.";
          else {
            Integer used = db.queryForObject("SELECT COUNT(*) FROM coupon_redemptions WHERE coupon_id=? AND user_id=?", Integer.class, couponId, customerId);
            if (used != null && used >= ((Number) c.get("per_user_limit")).intValue()) err = "You have already used this coupon.";
            else if (Boolean.TRUE.equals(c.get("first_booking_only"))) {
              Integer prior = db.queryForObject("SELECT COUNT(*) FROM bookings WHERE customer_id=? AND status NOT IN ('CANCELLED','REJECTED','EXPIRED')", Integer.class, customerId);
              if (prior != null && prior > 0) err = "This coupon is only for your first booking.";
            }
          }
          if (err == null) {
            BigDecimal v = (BigDecimal) c.get("discount_value");
            discount = "PERCENT".equals(c.get("discount_type")) ? subtotal.multiply(v).divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP) : v;
            if (c.get("max_discount") != null && discount.compareTo((BigDecimal) c.get("max_discount")) > 0) discount = (BigDecimal) c.get("max_discount");
            if (discount.compareTo(subtotal) > 0) discount = subtotal;
            applied = (String) c.get("code"); message = "Coupon applied. You save ₹" + discount.stripTrailingZeros().toPlainString();
          }
        }
        if (err != null) message = err;
      }
    }
    AppliedTax appliedTax=null;
    if (location!=null && location.taxPercent()!=null && basis!=null) {
      var versions=db.queryForList("""
        SELECT id,eligible FROM partner_tax_eligibility_versions WHERE provider_id=?
        AND effective_from<=UTC_TIMESTAMP() AND (effective_until IS NULL OR effective_until>UTC_TIMESTAMP())
        ORDER BY effective_from DESC,id DESC LIMIT 1
        """,providerId);
      if (!versions.isEmpty() && Boolean.TRUE.equals(versions.getFirst().get("eligible"))) {
        appliedTax=new AppliedTax(location.taxMode(),location.taxPercent(),((Number)versions.getFirst().get("id")).longValue());
      }
    }
    var totals=BookingTax.split(service,visit,discount,appliedTax==null?"NONE":appliedTax.mode(),
        appliedTax==null?null:appliedTax.percent());
    if (subtotal.add(totals.tax()).compareTo(MAX_AMOUNT)>0) throw new IllegalArgumentException("The price exceeds the booking amount limit.");
    return new Quote(totals.labour(),totals.travel(),totals.tax(),totals.discount(),totals.payable(),applied,message,
        offerVersion,policyVersion,basis,inspection,location,appliedTax,locationExceptionId);
  }
}
