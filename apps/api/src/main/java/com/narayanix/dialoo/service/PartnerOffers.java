package com.narayanix.dialoo.service;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;

/**
 * Rules for a partner's own offering of a catalogue service. The Admin decides the billing basis of a service
 * (services.pricing_type, which the checkout engine prices); the partner chooses a pricing model that fits it.
 * Prices, visit charges and the other details are always checked here on the server.
 */
public final class PartnerOffers {
  private PartnerOffers() {}

  public static final int MAX_CATEGORIES = 10;
  public static final BigDecimal MAX_VISIT_CHARGE = new BigDecimal("5000");

  /** Pricing models a partner may choose for each Admin billing basis. The first one is the default. */
  public static final Map<String, List<String>> MODELS = Map.of(
      "FIXED_PRICE", List.of("FIXED", "STARTING_FROM"),
      "HOURLY", List.of("PER_HOUR"),
      "UNIT_BASED", List.of("PER_UNIT"),
      "INSPECTION_QUOTE", List.of("INSPECTION", "CUSTOM_QUOTE"));

  public static List<String> allowedModels(String pricingType) {
    return MODELS.getOrDefault(pricingType == null ? "FIXED_PRICE" : pricingType, MODELS.get("FIXED_PRICE"));
  }

  public static String defaultModel(String pricingType) { return allowedModels(pricingType).getFirst(); }

  /** Models where the offer price is itself the visit/inspection fee, so a separate visit charge would bill twice. */
  public static boolean priceIsVisitFee(String model) { return "INSPECTION".equals(model) || "CUSTOM_QUOTE".equals(model); }

  /** Partner-editable details of one offer; null means "keep what is stored". */
  public record Details(String pricingModel, BigDecimal visitCharge, Integer durationMinutes, Boolean materialsIncluded,
      String notes, Integer experienceYears, Boolean available) {
    public static Details none() { return new Details(null, null, null, null, null, null, null); }
  }

  /**
   * Checks the details against the service's billing basis and returns them normalized.
   * {@code storedModel} is the offer's current model (null for a new offer).
   */
  public static Details validate(String pricingType, String storedModel, BigDecimal price, boolean enabled, Details d) {
    String model = d.pricingModel() == null ? (storedModel == null ? defaultModel(pricingType) : storedModel) : d.pricingModel().trim().toUpperCase(java.util.Locale.ROOT);
    if (!allowedModels(pricingType).contains(model)) {
      if (d.pricingModel() != null) throw new IllegalArgumentException("This pricing model does not fit this service.");
      model = defaultModel(pricingType); // the Admin changed the basis since; fall back to its default
    }
    BigDecimal visit = d.visitCharge();
    if (visit != null) {
      if (visit.signum() < 0 || visit.compareTo(MAX_VISIT_CHARGE) > 0) throw new IllegalArgumentException("Visit charge must be between 0 and 5000.");
      if (visit.stripTrailingZeros().scale() > 2) throw new IllegalArgumentException("Visit charge can have at most two decimal places.");
      if (visit.signum() > 0 && priceIsVisitFee(model)) throw new IllegalArgumentException("For inspection and quotation services the price is the visit fee. Set the visit charge to 0.");
    }
    if (priceIsVisitFee(model)) visit = BigDecimal.ZERO;
    if (d.durationMinutes() != null && (d.durationMinutes() < 5 || d.durationMinutes() > 10080)) throw new IllegalArgumentException("Duration must be between 5 minutes and 7 days.");
    if (d.experienceYears() != null && (d.experienceYears() < 0 || d.experienceYears() > 70)) throw new IllegalArgumentException("Experience must be between 0 and 70 years.");
    String notes = d.notes() == null ? null : d.notes().strip();
    if (notes != null && notes.length() > 500) throw new IllegalArgumentException("Notes can be at most 500 characters.");
    if (price != null) {
      if (price.signum() < 0) throw new IllegalArgumentException("Price cannot be negative.");
      if (price.stripTrailingZeros().scale() > 2) throw new IllegalArgumentException("Price can have at most two decimal places.");
      if (enabled && price.signum() == 0 && !"CUSTOM_QUOTE".equals(model)) throw new IllegalArgumentException("Set a price above 0 before enabling this service.");
    }
    return new Details(model, visit, d.durationMinutes(), d.materialsIncluded(), notes, d.experienceYears(), d.available());
  }
}
