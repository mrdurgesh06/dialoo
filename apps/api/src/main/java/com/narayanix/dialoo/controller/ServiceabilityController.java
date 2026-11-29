package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.RequestThrottle;
import com.narayanix.dialoo.service.ServiceAreaService;
import jakarta.servlet.http.HttpServletRequest;
import java.util.Map;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * "Does Dialoo serve this spot?" - public (guests browse too), cheap (one indexed city lookup, no Google call), rate limited per IP.
 * Status: SERVICEABLE | OUTSIDE_COVERAGE | CATEGORY_UNAVAILABLE | NO_PARTNERS_AVAILABLE. No partner coordinates are ever returned.
 */
@RestController @RequestMapping("/api/v1")
public class ServiceabilityController {
  private final ServiceAreaService areas;
  private final RequestThrottle throttle = new RequestThrottle(60, 60_000);
  public ServiceabilityController(ServiceAreaService areas) { this.areas = areas; }

  @GetMapping("/serviceability")
  public Map<String, Object> check(@RequestParam double lat, @RequestParam double lng, @RequestParam(required = false) String categorySlug, HttpServletRequest req) {
    if (!Double.isFinite(lat) || !Double.isFinite(lng) || lat < -90 || lat > 90 || lng < -180 || lng > 180) throw new IllegalArgumentException("Invalid coordinates");
    throttle.check(req.getRemoteAddr(), "Too many requests. Please wait a minute.");
    return areas.check(lat, lng, categorySlug == null || categorySlug.length() > 60 ? null : categorySlug);
  }
}
