package com.narayanix.dialoo.service;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/**
 * One definition of "is Dialoo available here?" shared by the geo lookup, the serviceability API and booking creation.
 * Coverage = the nearest ACTIVE city is within {@link #SERVICEABLE_KM}. Whether a partner happens to be online right now never decides
 * coverage; it only decides the softer status NO_PARTNERS_AVAILABLE (and only when a category is asked about).
 */
@Service
public class ServiceAreaService {
  public static final int SERVICEABLE_KM = 60;

  public enum Status { SERVICEABLE, OUTSIDE_COVERAGE, CATEGORY_UNAVAILABLE, NO_PARTNERS_AVAILABLE }

  public record Area(Long cityId, String cityName, Double distanceKm, boolean covered) {}

  private final JdbcTemplate db;
  public ServiceAreaService(JdbcTemplate db) { this.db = db; }

  /** Nearest active city (Haversine in SQL; the cities table is small). */
  public Area nearestCity(double lat, double lng) {
    List<Map<String, Object>> rows = db.queryForList(
      "SELECT id,name, ROUND(6371*2*ASIN(SQRT(POWER(SIN(RADIANS(latitude-?)/2),2)+COS(RADIANS(?))*COS(RADIANS(latitude))*POWER(SIN(RADIANS(longitude-?)/2),2))),1) AS km " +
      "FROM cities WHERE is_active=TRUE AND latitude IS NOT NULL ORDER BY km ASC LIMIT 1", lat, lat, lng);
    if (rows.isEmpty()) return new Area(null, null, null, false);
    Map<String, Object> c = rows.get(0); double km = ((Number) c.get("km")).doubleValue();
    return new Area(((Number) c.get("id")).longValue(), (String) c.get("name"), km, km <= SERVICEABLE_KM);
  }

  /** Full answer for the serviceability endpoint. {@code categorySlug} is optional. */
  public Map<String, Object> check(double lat, double lng, String categorySlug) {
    Area area = nearestCity(lat, lng);
    int approved = 0, online = 0;
    boolean wantsCategory = categorySlug != null && !categorySlug.isBlank();
    if (area.covered() && wantsCategory) {
      String base = "SELECT COUNT(DISTINCT p.id) FROM providers p JOIN provider_categories pc ON pc.provider_id=p.id AND pc.status='ACTIVE' JOIN categories c ON c.id=pc.category_id WHERE p.status='APPROVED' AND p.deleted_at IS NULL AND p.city_id=? AND c.slug=?";
      approved = count(base, area.cityId(), categorySlug.trim());
      online = approved == 0 ? 0 : count(base + " AND p.available_now=TRUE", area.cityId(), categorySlug.trim());
    }
    Status s = classify(area.covered(), wantsCategory, approved, online);
    Map<String, Object> out = new LinkedHashMap<>();
    out.put("status", s.name()); out.put("serviceable", s == Status.SERVICEABLE || s == Status.NO_PARTNERS_AVAILABLE);
    out.put("cityId", area.cityId()); out.put("cityName", area.cityName()); out.put("distanceToCityKm", area.distanceKm());
    if (wantsCategory && area.covered()) { out.put("approvedPartners", approved); out.put("onlinePartners", online); }
    return out;
  }

  /** Pure decision table (unit tested). */
  public static Status classify(boolean covered, boolean categoryAsked, int approvedForCategory, int onlineForCategory) {
    if (!covered) return Status.OUTSIDE_COVERAGE;
    if (!categoryAsked) return Status.SERVICEABLE;
    if (approvedForCategory <= 0) return Status.CATEGORY_UNAVAILABLE;
    if (onlineForCategory <= 0) return Status.NO_PARTNERS_AVAILABLE;
    return Status.SERVICEABLE;
  }

  private int count(String sql, Object... args) { Integer n = db.queryForObject(sql, Integer.class, args); return n == null ? 0 : n; }
}
