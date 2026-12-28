package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.PermissionService;
import com.narayanix.dialoo.service.Sql;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class LocationPricingController {
  public record Policy(@NotNull @Pattern(regexp="GLOBAL|STATE|DISTRICT|CITY|AREA") String scope,
      Long cityId, @DecimalMin("-90") @DecimalMax("90") BigDecimal latitude,
      @DecimalMin("-180") @DecimalMax("180") BigDecimal longitude,
      @DecimalMin("0.1") @DecimalMax("60") BigDecimal radiusKm,
      @PositiveOrZero @Digits(integer=8,fraction=2) BigDecimal minimum,
      @PositiveOrZero @Digits(integer=8,fraction=2) BigDecimal recommended,
      @PositiveOrZero @Digits(integer=8,fraction=2) BigDecimal maximum,
      @NotNull @PositiveOrZero @Digits(integer=8,fraction=2) BigDecimal travel,
      boolean materialsIncluded,
      @Size(max=500) String includedEn,@Size(max=500) String includedHi,
      @Size(max=500) String excludedEn,@Size(max=500) String excludedHi,
      @NotNull LocalDateTime effectiveFrom,LocalDateTime effectiveUntil, @Pattern(regexp="NONE|INCLUSIVE|EXCLUSIVE") String taxMode,
      @DecimalMin("0.01") @DecimalMax("100") @Digits(integer=3,fraction=2) BigDecimal taxPercent) {}

  private final JdbcTemplate db;
  private final Sql sql;
  private final PermissionService permissions;
  private final CurrentUser user;
  private final AuditService audit;

  public LocationPricingController(JdbcTemplate db,Sql sql,PermissionService permissions,CurrentUser user,AuditService audit) {
    this.db=db;
    this.sql=sql;
    this.permissions=permissions;
    this.user=user;
    this.audit=audit;
  }

  @GetMapping("/admin/services/{id}/location-pricing")
  public List<Map<String,Object>> adminPolicies(@PathVariable long id,Authentication actor) {
    permissions.require(actor,"CATALOG_MANAGE");
    return db.queryForList("""
      SELECT p.*,c.name AS city_name FROM service_location_price_policies p LEFT JOIN cities c ON c.id=p.anchor_city_id
      WHERE p.service_id=? ORDER BY p.id DESC LIMIT 100
      """,id);
  }

  @GetMapping("/provider/service-pricing/{id}/location-policies")
  public List<Map<String,Object>> partnerPolicies(@PathVariable long id,Authentication actor) {
    return db.queryForList("""
      SELECT l.id,l.scope,c.name AS city_name,l.minimum_rate,l.recommended_rate,l.maximum_rate,l.travel_charge,
             l.materials_included,l.effective_from,l.effective_until
      FROM providers p JOIN services s ON EXISTS (SELECT 1 FROM provider_categories pcx WHERE pcx.provider_id=p.id AND pcx.category_id=s.category_id AND pcx.status='ACTIVE')
      JOIN service_location_price_policies l ON l.service_id=s.id LEFT JOIN cities c ON c.id=l.anchor_city_id
      WHERE p.user_id=? AND p.deleted_at IS NULL AND s.id=? ORDER BY l.id DESC LIMIT 50
      """,user.id(actor),id);
  }

  @PostMapping("/admin/services/{id}/location-pricing")
  @Transactional
  public Map<String,Object> add(@PathVariable long id,@RequestBody @Valid Policy p,Authentication actor,HttpServletRequest request) {
    permissions.require(actor,"CATALOG_MANAGE");
    boolean global="GLOBAL".equals(p.scope()), area="AREA".equals(p.scope());
    if ((p.cityId()==null)!=global || (area && (p.latitude()==null||p.longitude()==null||p.radiusKm()==null))) {
      throw new IllegalArgumentException("Choose a city anchor and, for an area, a centre and radius.");
    }
    if (!global && db.queryForList("SELECT id FROM cities WHERE id=? AND is_active=TRUE",Long.class,p.cityId()).isEmpty()) {
      throw new IllegalArgumentException("Select an active city.");
    }
    if (p.effectiveUntil()!=null && !p.effectiveUntil().isAfter(p.effectiveFrom())) {
      throw new IllegalArgumentException("End time must be after the start time.");
    }
    if (ServicePricingController.outOfOrder(p.minimum(),p.maximum()) ||
        ServicePricingController.outOfOrder(p.minimum(),p.recommended()) ||
        ServicePricingController.outOfOrder(p.recommended(),p.maximum())) {
      throw new IllegalArgumentException("Invalid rate bounds.");
    }
    String taxMode=p.taxMode()==null?"NONE":p.taxMode();
    if ("NONE".equals(taxMode) != (p.taxPercent()==null)) throw new IllegalArgumentException("Specify a rate only for a taxable mode.");

    long actorId=user.id(actor);
    long version=sql.insert("""
      INSERT INTO service_location_price_policies(service_id,scope,anchor_city_id,center_lat,center_lng,radius_km,
        minimum_rate,recommended_rate,maximum_rate,travel_charge,materials_included,included_en,included_hi,excluded_en,
        excluded_hi,effective_from,effective_until,created_by,tax_mode,tax_percent)
      VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
      """,id,p.scope(),p.cityId(),area?p.latitude():null,area?p.longitude():null,area?p.radiusKm():null,
      p.minimum(),p.recommended(),p.maximum(),p.travel(),p.materialsIncluded(),p.includedEn(),p.includedHi(),
      p.excludedEn(),p.excludedHi(),p.effectiveFrom(),p.effectiveUntil(),actorId,taxMode,p.taxPercent());
    audit.log(actorId,"LOCATION_PRICING_CREATED","SERVICE",Long.toString(id),"Version "+version,request.getRemoteAddr());
    return Map.of("id",version);
  }
}
