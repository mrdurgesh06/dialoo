package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.AddressService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.PricingService;
import com.narayanix.dialoo.service.JwtService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

/** Signed-in customer extras: checkout price preview, favourites, saved addresses, confirmed service location. */
@RestController @RequestMapping("/api/v1")
public class CustomerController {
  public record PreviewReq(@NotNull Long providerId, Long serviceId, String couponCode, Integer requestedMinutes, java.math.BigDecimal requestedQuantity, Double latitude, Double longitude) {}
  /** The first three fields are the original contract (older app versions send only these); everything after isDefault is optional. */
  public record AddressReq(@Pattern(regexp = "HOME|OFFICE|FARM|SHOP|OTHER") String label, @NotBlank @Size(max = 255) String addressLine, Boolean isDefault,
      @DecimalMin("-90") @DecimalMax("90") Double latitude, @DecimalMin("-180") @DecimalMax("180") Double longitude, @Size(max = 255) String placeId,
      @Size(max = 60) String houseNo, @Size(max = 160) String building, @Size(max = 120) String landmark, @Size(max = 120) String locality, @Size(max = 100) String city,
      @Size(max = 80) String district, @Size(max = 80) String state, @Size(max = 10) String pincode, @Size(max = 60) String country,
      @Size(max = 40) String customLabel, @Size(max = 120) String contactName, @Size(max = 20) String contactPhone, @Size(max = 300) String partnerInstructions) {
    AddressService.Draft draft() {
      return new AddressService.Draft(label, customLabel, addressLine, isDefault, latitude, longitude, placeId, houseNo, building, landmark, locality, city, district, state, pincode, country, contactName, contactPhone, partnerInstructions);
    }
  }
  /** The customer's confirmed service location (what they browse and book around). */
  public record SelectedReq(@NotNull @DecimalMin("-90") @DecimalMax("90") Double latitude, @NotNull @DecimalMin("-180") @DecimalMax("180") Double longitude,
      @Pattern(regexp = "PIN|AREA") String precision, @Pattern(regexp = "SAVED|GPS|SEARCH|MAP|CITY") String source, Long savedAddressId, Long cityId, @Size(max = 255) String placeId, @Size(max = 40) String label) {}

  private final JdbcTemplate db; private final CurrentUser me; private final PricingService pricing; private final AddressService addresses;
  public CustomerController(JdbcTemplate db, CurrentUser me, PricingService pricing, AddressService addresses, JwtService jwt) { this.db = db; this.me = me; this.pricing = pricing; this.addresses = addresses; this.jwt = jwt; }

  private final JwtService jwt;

  @PostMapping("/checkout/preview") public Map<String, Object> preview(@Valid @RequestBody PreviewReq r, Authentication a) {
    long uid = me.id(a);
    if (db.queryForList("SELECT p.id FROM providers p JOIN users u ON u.id=p.user_id AND u.enabled=TRUE WHERE p.id=? AND p.status='APPROVED' AND p.deleted_at IS NULL", Long.class, r.providerId()).isEmpty()) throw new IllegalArgumentException("Provider not found or not approved");
    var q = pricing.quote(r.providerId(), r.serviceId(), uid, r.couponCode(), r.requestedMinutes(), r.requestedQuantity(),r.latitude(),r.longitude(),false);
    String token = jwt.createChallenge(PricingService.quoteSubject(uid, r.providerId(), r.serviceId(), q),
      PricingService.QUOTE_TYPE, PricingService.QUOTE_SECONDS);
    var result = new java.util.LinkedHashMap<String,Object>(Map.of(
      "quoteToken", token, "quoteValidSeconds", PricingService.QUOTE_SECONDS, "revenueMode", "FREE",
      "serviceAmount", q.serviceAmount(), "visitFee", q.visitFee(), "taxAmount", q.taxAmount(), "discount", q.discount(),
      "total", q.total(), "couponApplied", q.couponCode() != null, "couponMessage", q.couponMessage() == null ? "" : q.couponMessage()));
    if (q.inspection() != null) result.put("inspectionPolicy", q.inspection());
    if (q.basis() != null) result.put("pricingBasis",q.basis());
    if (q.location() != null) result.put("locationPolicy",q.location());
    if (q.appliedTax()!=null) result.put("taxTreatment",q.appliedTax().mode());
    return result;
  }

  @GetMapping("/me/favourites") public List<Long> favourites(Authentication a) {
    return db.queryForList("SELECT provider_id FROM favourite_providers WHERE user_id=? ORDER BY id DESC", Long.class, me.id(a));
  }
  @PostMapping("/me/favourites/{providerId}") public Map<String, Object> addFav(@PathVariable long providerId, Authentication a) {
    db.update("INSERT IGNORE INTO favourite_providers(user_id,provider_id) VALUES(?,?)", me.id(a), providerId);
    return Map.of("favourite", true);
  }
  @DeleteMapping("/me/favourites/{providerId}") public Map<String, Object> removeFav(@PathVariable long providerId, Authentication a) {
    db.update("DELETE FROM favourite_providers WHERE user_id=? AND provider_id=?", me.id(a), providerId);
    return Map.of("favourite", false);
  }

  // ---- saved addresses: identity always comes from the JWT principal; ownership is checked inside AddressService ----
  @GetMapping("/me/addresses") public List<Map<String, Object>> addresses(Authentication a) { return addresses.list(me.id(a)); }
  @PostMapping("/me/addresses") public Map<String, Object> addAddress(@Valid @RequestBody AddressReq r, Authentication a) { return addresses.create(me.id(a), r.draft()); }
  @PutMapping("/me/addresses/{id}") public Map<String, Object> updateAddress(@PathVariable long id, @Valid @RequestBody AddressReq r, Authentication a) { return addresses.update(me.id(a), id, r.draft()); }
  @PostMapping("/me/addresses/{id}/default") public Map<String, Object> defaultAddress(@PathVariable long id, Authentication a) { return addresses.setDefault(me.id(a), id); }
  @DeleteMapping("/me/addresses/{id}") public Map<String, Object> deleteAddress(@PathVariable long id, Authentication a) { return addresses.delete(me.id(a), id); }

  // ---- confirmed service location (restored after login / app restart) ----
  @GetMapping("/me/service-location") public Map<String, Object> serviceLocation(Authentication a) { return addresses.getSelected(me.id(a)); }
  @PutMapping("/me/service-location") public Map<String, Object> saveServiceLocation(@Valid @RequestBody SelectedReq r, Authentication a) {
    return addresses.saveSelected(me.id(a), new AddressService.Selected(r.latitude(), r.longitude(), r.precision(), r.source(), r.savedAddressId(), r.cityId(), r.placeId(), r.label()));
  }
  @DeleteMapping("/me/service-location") public Map<String, Object> clearServiceLocation(Authentication a) { return addresses.clearSelected(me.id(a)); }
}
