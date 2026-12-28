package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.media.BannerMedia;
import com.narayanix.dialoo.media.FeatureMedia;
import com.narayanix.dialoo.media.ProfileMediaService;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

/** Public discovery APIs: categories, services, cities, banners, offers, search (SRS 10.3, 10.6, 10.7). */
@RestController @RequestMapping("/api/v1")
public class CatalogController {
  private final JdbcTemplate db;
  private final com.narayanix.dialoo.service.ServiceAreaService areas;
  private final com.narayanix.dialoo.service.PricingService pricing;
  private final com.narayanix.dialoo.service.SettingsService settings;
  private final BannerMedia bannerMedia;
  private final FeatureMedia media;
  private final ProfileMediaService profiles;
  public CatalogController(JdbcTemplate db, BannerMedia bannerMedia, FeatureMedia media, ProfileMediaService profiles, com.narayanix.dialoo.service.ServiceAreaService areas,
      com.narayanix.dialoo.service.PricingService pricing, com.narayanix.dialoo.service.SettingsService settings) { this.areas=areas; this.pricing=pricing; this.settings=settings; this.profiles=profiles; this.db = db; this.bannerMedia = bannerMedia; this.media = media; }

  @GetMapping("/health") public Map<String, Object> health() {
    return Map.of("status", "UP", "service", "Dialoo API", "apiVersion", "v2", "time", java.time.Instant.now().toString());
  }

  @GetMapping("/categories") public List<Map<String, Object>> categories() {
    return db.queryForList("SELECT c.id,c.name,c.name_hi,c.slug,c.icon,c.description,c.description_hi,c.is_featured,c.eta_minutes,c.base_visit_fee," +
      "(SELECT COUNT(DISTINCT p.id) FROM provider_categories pc JOIN providers p ON p.id=pc.provider_id WHERE pc.category_id=c.id AND pc.status='ACTIVE' AND p.status='APPROVED' AND p.deleted_at IS NULL) AS provider_count " +
      "FROM categories c WHERE c.active=TRUE ORDER BY c.display_order,c.name");
  }

  @GetMapping("/categories/{slug}/services") public List<Map<String, Object>> services(@PathVariable String slug) {
    return db.queryForList("SELECT s.id,s.name,s.name_hi,s.slug,s.description,s.description_hi,s.base_price,s.duration_minutes FROM services s JOIN categories c ON c.id=s.category_id WHERE c.slug=? AND s.is_active=TRUE ORDER BY s.base_price", slug);
  }

  @GetMapping("/cities") public List<Map<String, Object>> cities() {
    return db.queryForList("SELECT c.id,c.name,c.latitude,c.longitude,d.name AS district,s.name AS state FROM cities c JOIN districts d ON d.id=c.district_id JOIN states s ON s.id=d.state_id WHERE c.is_active=TRUE ORDER BY c.name");
  }

  @GetMapping("/banners")
  public ResponseEntity<List<Map<String, Object>>> banners(@RequestParam(defaultValue = "BOTH") String platform) {
    if (!List.of("APP", "WEB", "BOTH").contains(platform)) throw new IllegalArgumentException("Invalid banner platform.");
    var rows = db.queryForList("""
        SELECT id, title, subtitle, emoji, gradient, cta_label, target_category_slug, coupon_code,
          presentation, mobile_blob_path, desktop_blob_path, DATE_FORMAT(ends_at,'%Y-%m-%dT%H:%i:%sZ') AS expires_at_utc
        FROM banners
        WHERE is_active=TRUE AND (starts_at IS NULL OR starts_at<=UTC_TIMESTAMP())
          AND (ends_at IS NULL OR ends_at>UTC_TIMESTAMP())
          AND (presentation IS NULL OR JSON_UNQUOTE(JSON_EXTRACT(presentation, '$.platform')) IN ('BOTH', ?))
        ORDER BY display_order, id
        """, platform).stream().map(bannerMedia::publicDisplay).toList();
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(rows);
  }

  @GetMapping("/banners/{id}/public-artwork/{variant}")
  public ResponseEntity<Map<String,Object>> publicBannerArtwork(@PathVariable long id,@PathVariable String variant,
      @RequestParam String platform) {
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(bannerMedia.publicArtwork(id,variant,platform));
  }

  @GetMapping("/coupons/available") public List<Map<String, Object>> coupons() {
    return db.queryForList("SELECT code,description,discount_type,discount_value,max_discount,min_order,first_booking_only FROM coupons WHERE is_active=TRUE AND valid_from<=UTC_TIMESTAMP() AND (valid_until IS NULL OR valid_until>UTC_TIMESTAMP()) AND (usage_limit IS NULL OR used_count<usage_limit) ORDER BY discount_value DESC");
  }

  /** Typeahead: services, categories and providers matching the text. */
  @GetMapping("/search/suggest") public Map<String, Object> suggest(@RequestParam String q) {
    String term = q == null ? "" : q.trim();
    if (term.length() < 2) return Map.of("categories", List.of(), "services", List.of(), "providers", List.of());
    String like = "%" + term.replace("%", "").replace("_", "") + "%";
    var partners=db.queryForList("SELECT id,business_name,category,avatar_emoji,avatar_index FROM v_provider_search WHERE business_name LIKE ? ORDER BY average_rating DESC LIMIT 4",like);
    profiles.addPartnerArtwork(partners,"id","photo_url");
    return Map.of(
      "categories", db.queryForList("SELECT name,name_hi,slug,icon FROM categories WHERE active=TRUE AND (name LIKE ? OR description LIKE ? OR name_hi LIKE ? OR description_hi LIKE ?) ORDER BY display_order LIMIT 4", like, like, like, like),
      "services", db.queryForList("SELECT s.name,s.name_hi,s.base_price,c.slug AS category_slug,c.icon FROM services s JOIN categories c ON c.id=s.category_id WHERE s.is_active=TRUE AND (s.name LIKE ? OR s.name_hi LIKE ?) ORDER BY s.name LIMIT 5", like, like),
      "providers", partners);
  }

  @GetMapping("/providers") public List<Map<String, Object>> providers(
      @RequestParam(required = false) Long categoryId, @RequestParam(required = false) String categorySlug,
      @RequestParam(required = false) Long serviceId, @RequestParam(required = false) Integer minExperience,
      @RequestParam(required = false) String city, @RequestParam(required = false) Long cityId,
      @RequestParam(required = false) String q, @RequestParam(required = false) Boolean available,
      @RequestParam(required = false) Boolean verified, @RequestParam(required = false) BigDecimal minRating,
      @RequestParam(required = false) BigDecimal maxPrice, @RequestParam(required = false) Boolean emergency,
      @RequestParam(required = false) Double lat, @RequestParam(required = false) Double lng,
      @RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "20") int size,
      @RequestParam(defaultValue = "best") String sort) {
    if (!com.narayanix.dialoo.service.AddressRules.validCoordinates(lat,lng)) throw new IllegalArgumentException("Invalid discovery pin.");
    boolean geo = lat != null;
    String slug=categorySlug==null || categorySlug.isBlank() ? null : categorySlug;
    boolean categoryComparison=serviceId==null && (categoryId!=null || slug!=null);
    var area=geo && (serviceId!=null || categoryComparison) ? areas.nearestCity(lat,lng) : null;
    if (area!=null && !area.covered()) return List.of();
    var location=serviceId==null ? null : pricing.discoveryPolicy(serviceId,area,lat,lng);
    String distance = geo ? "ROUND(6371*2*ASIN(SQRT(POWER(SIN(RADIANS(latitude-?)/2),2)+COS(RADIANS(?))*COS(RADIANS(latitude))*POWER(SIN(RADIANS(longitude-?)/2),2))),1)" : "NULL";
    String rate = categoryComparison ? "category_rates.bookable_rate" : serviceId == null ? "v.price_from" : "offer.price";
    List<Object> args = new ArrayList<>();
    if (geo) { args.add(lat); args.add(lat); args.add(lng); }
    StringBuilder sb = new StringBuilder("SELECT v.*, " + distance + " AS distance_km");
    if (serviceId != null) sb.append(", offer.price AS selected_service_price, pricing.pricing_type, pricing.unit_label, offer.pricing_model AS selected_pricing_model, offer.visit_charge AS selected_visit_charge, COALESCE(offer_detail.duration_minutes,pricing.duration_minutes) AS selected_duration_minutes, offer_detail.experience_years AS selected_experience_years, offer_detail.materials_included AS selected_materials_included");
    if (categoryComparison) sb.append(", category_rates.bookable_rate");
    sb.append(" FROM v_provider_search v");
    if (categoryComparison) {
      var categoryServices=db.queryForList("""
        SELECT s.id FROM services s JOIN categories c ON c.id=s.category_id
        WHERE s.is_active=TRUE AND (? IS NULL OR c.id=?) AND (? IS NULL OR c.slug=?)
        """,Long.class,categoryId,categoryId,slug,slug);
      if (categoryServices.isEmpty()) return List.of();
      sb.append(" JOIN (SELECT provider_id, MIN(price) AS bookable_rate FROM v_bookable_service_offers offer WHERE ");
      var predicates=new ArrayList<String>();
      var policies=pricing.discoveryPolicies(categoryServices,area,lat,lng);
      for (long id : categoryServices) {
        var policy=policies.get(id);
        String predicate="(service_id=?";
        args.add(id);
        predicates.add(predicate+locationRateCondition(policy,args)+")");
      }
      sb.append(String.join(" OR ",predicates)).append(" GROUP BY provider_id) category_rates ON category_rates.provider_id=v.id");
    }
    if (serviceId != null) sb.append(" JOIN v_bookable_service_offers offer ON offer.provider_id=v.id AND offer.service_id=? JOIN services pricing ON pricing.id=offer.service_id JOIN provider_services offer_detail ON offer_detail.provider_id=offer.provider_id AND offer_detail.service_id=offer.service_id");
    sb.append(" WHERE 1=1");
    if (serviceId != null) args.add(serviceId);
    sb.append(locationRateCondition(location,args));
    if (area!=null && settings.getInt("BOOKING_ENFORCE_PROVIDER_RADIUS",0)==1) {
      sb.append(" AND (v.latitude IS NULL OR v.longitude IS NULL OR NOT EXISTS (SELECT 1 FROM providers p WHERE p.id=v.id AND p.service_radius_km IS NOT NULL AND ")
        .append(distance.substring(6,distance.length()-3).replace("latitude","v.latitude").replace("longitude","v.longitude"))
        .append(">p.service_radius_km))");
      args.add(lat);args.add(lat);args.add(lng);
    }
    if (minExperience != null) { sb.append(" AND v.years_experience>=?"); args.add(minExperience); }
    // A partner matches every category they work in; category/category_slug in each row stay the primary category.
    if (categoryId != null) { sb.append(" AND EXISTS (SELECT 1 FROM provider_categories pcx WHERE pcx.provider_id=v.id AND pcx.status='ACTIVE' AND pcx.category_id=?)"); args.add(categoryId); }
    if (categorySlug != null && !categorySlug.isBlank()) { sb.append(" AND EXISTS (SELECT 1 FROM provider_categories pcx JOIN categories cx ON cx.id=pcx.category_id WHERE pcx.provider_id=v.id AND pcx.status='ACTIVE' AND cx.slug=?)"); args.add(categorySlug); }
    if (cityId != null) { sb.append(" AND v.city_id=?"); args.add(cityId); }
    if (city != null && !city.isBlank()) { sb.append(" AND LOWER(v.city)=LOWER(?)"); args.add(city.trim()); }
    if (q != null && !q.isBlank()) {
      String like = "%" + q.trim().replace("%", "").replace("_", "") + "%";
      sb.append(" AND (v.business_name LIKE ? OR v.description LIKE ? OR v.category LIKE ? OR v.category_hi LIKE ? OR EXISTS (SELECT 1 FROM v_bookable_service_offers ps JOIN services s ON s.id=ps.service_id WHERE ps.provider_id=v.id AND (s.name LIKE ? OR s.name_hi LIKE ?)))");
      args.add(like); args.add(like); args.add(like); args.add(like); args.add(like); args.add(like);
    }
    if (available != null && available) sb.append(" AND v.available_now=TRUE");
    if (verified != null && verified) sb.append(" AND v.verified=TRUE");
    if (emergency != null && emergency) sb.append(" AND v.emergency_available=TRUE");
    if (minRating != null) { sb.append(" AND v.average_rating>=?"); args.add(minRating); }
    if (maxPrice != null) { sb.append(" AND ").append(rate).append("<=?"); args.add(maxPrice); }
    String order = switch (sort.toLowerCase(Locale.ROOT)) {
      case "rating" -> " ORDER BY v.average_rating DESC, v.review_count DESC, v.id DESC";
      case "price" -> " ORDER BY " + rate + " ASC, v.id DESC";
      case "experience" -> " ORDER BY v.years_experience DESC, v.id DESC";
      case "fastest" -> " ORDER BY v.available_now DESC, v.avg_response_minutes ASC, v.id DESC";
      case "nearest" -> geo ? " ORDER BY (distance_km IS NULL), distance_km ASC, v.available_now DESC, v.id DESC" : " ORDER BY v.id DESC";
      default -> " ORDER BY v.available_now DESC, v.verified DESC, v.average_rating DESC, v.completed_jobs_count DESC, v.id DESC";
    };
    int safeSize = Math.min(Math.max(size, 1), 50), safePage = Math.max(page, 0);
    sb.append(order).append(" LIMIT ? OFFSET ?"); args.add(safeSize); args.add((long) safePage * safeSize);
    List<Map<String, Object>> rows = db.queryForList(sb.toString(), args.toArray());
    profiles.addPartnerArtwork(rows,"id","photo_url");
    rows.forEach(r -> {
      r.remove("user_id");
      if (categoryComparison) r.put("price_from",r.remove("bookable_rate"));
      if (location!=null) {
        r.put("selected_location_policy_id",location.id());
        r.put("selected_travel_charge",location.travel());
      }
    });
    return rows;
  }

  private String locationRateCondition(com.narayanix.dialoo.service.PricingService.LocationPolicy policy,List<Object> args) {
    if (policy==null || (policy.minimum()==null && policy.maximum()==null)) return "";
    StringBuilder sql=new StringBuilder(" AND ((1=1");
    if (policy.minimum()!=null) { sql.append(" AND offer.price>=?"); args.add(policy.minimum()); }
    if (policy.maximum()!=null) { sql.append(" AND offer.price<=?"); args.add(policy.maximum()); }
    args.add(policy.id());
    return sql.append("""
      ) OR EXISTS (SELECT 1 FROM partner_price_exceptions e
        WHERE e.provider_id=offer.provider_id AND e.service_id=offer.service_id
          AND e.policy_version=offer.pricing_policy_version AND e.proposed_price=offer.price
          AND e.location_policy_id=? AND e.status='APPROVED'))
      """).toString();
  }

  @GetMapping("/providers/summaries") public List<Map<String, Object>> providerSummaries(@RequestParam List<Long> ids) {
    if (ids.size() > 12 || ids.stream().anyMatch(id -> id == null || id <= 0))
      throw new IllegalArgumentException("Invalid provider selection");
    var unique = ids.stream().distinct().toList();
    if (unique.isEmpty()) return List.of();
    String markers = String.join(",", java.util.Collections.nCopies(unique.size(), "?"));
    var rows = db.queryForList("SELECT * FROM v_provider_search WHERE id IN (" + markers + ")", unique.toArray());
    profiles.addPartnerArtwork(rows, "id", "photo_url");
    rows.forEach(row -> row.remove("user_id"));
    return rows;
  }

  @GetMapping("/providers/{id}") public Map<String, Object> provider(@PathVariable long id) {
    List<Map<String, Object>> rows = db.queryForList("SELECT * FROM v_provider_search WHERE id=?", id);
    if (rows.isEmpty()) throw new IllegalArgumentException("Provider not found");
    Map<String, Object> out = new java.util.LinkedHashMap<>(rows.get(0));
    profiles.addPartnerArtwork(List.of(out),"id","photo_url");
    out.remove("user_id");
    out.put("services", db.queryForList("""
        SELECT s.id,s.name,s.name_hi,ps.price,COALESCE(d.duration_minutes,s.duration_minutes) AS duration_minutes,s.pricing_type,s.unit_label,
               ps.pricing_model,ps.visit_charge,d.materials_included,d.notes,d.experience_years,
               c.id AS category_id,c.name AS category,c.name_hi AS category_hi
        FROM v_bookable_service_offers ps JOIN services s ON s.id=ps.service_id JOIN categories c ON c.id=s.category_id
        JOIN provider_services d ON d.provider_id=ps.provider_id AND d.service_id=ps.service_id
        WHERE ps.provider_id=? ORDER BY c.name, ps.price
        """, id));
    out.put("categories", db.queryForList("""
        SELECT c.id,c.name,c.name_hi,c.slug,c.icon,pc.is_primary FROM provider_categories pc JOIN categories c ON c.id=pc.category_id
        WHERE pc.provider_id=? AND pc.status='ACTIVE' AND c.active=TRUE ORDER BY pc.is_primary DESC,c.display_order,c.name
        """, id));
    var reviews = db.queryForList("""
        SELECT id,rating,comment,provider_response,created_at FROM reviews
        WHERE provider_id=? AND status='PUBLISHED' ORDER BY created_at DESC,id DESC LIMIT 10
        """, id);
    var assets = media.listByParent(FeatureMedia.Purpose.REVIEW, reviews.stream()
        .map(review -> ((Number) review.get("id")).longValue()).toList());
    for (var review : reviews) {
      review.put("media", assets.getOrDefault(((Number) review.get("id")).longValue(), List.of()));
    }
    out.put("reviews", reviews);
    out.put("rating_distribution", db.queryForList("""
        SELECT rating,COUNT(*) AS total FROM reviews
        WHERE provider_id=? AND status='PUBLISHED' GROUP BY rating ORDER BY rating DESC
        """, id));
    return out;
  }
}
