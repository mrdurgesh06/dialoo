package com.narayanix.dialoo.service;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

class PartnerOffersTest {
  private static PartnerOffers.Details model(String m) { return new PartnerOffers.Details(m, null, null, null, null, null, null); }

  @Test
  void pricingModelMustFitTheAdminBillingBasis() {
    assertEquals("FIXED", PartnerOffers.validate("FIXED_PRICE", null, BigDecimal.TEN, true, PartnerOffers.Details.none()).pricingModel());
    assertEquals("STARTING_FROM", PartnerOffers.validate("FIXED_PRICE", null, BigDecimal.TEN, true, model("starting_from")).pricingModel());
    assertEquals("PER_HOUR", PartnerOffers.validate("HOURLY", null, BigDecimal.TEN, true, PartnerOffers.Details.none()).pricingModel());
    assertThrows(IllegalArgumentException.class, () -> PartnerOffers.validate("HOURLY", null, BigDecimal.TEN, true, model("FIXED")));
    assertThrows(IllegalArgumentException.class, () -> PartnerOffers.validate("UNIT_BASED", null, BigDecimal.TEN, true, model("CUSTOM_QUOTE")));
    // A stored model that no longer fits (the Admin changed the basis) falls back to the basis default.
    assertEquals("PER_HOUR", PartnerOffers.validate("HOURLY", "FIXED", BigDecimal.TEN, true, PartnerOffers.Details.none()).pricingModel());
  }

  @Test
  void detailsAreBoundedAndInspectionPriceIsTheVisitFee() {
    var visit = new PartnerOffers.Details(null, new BigDecimal("100"), null, null, null, null, null);
    assertThrows(IllegalArgumentException.class, () -> PartnerOffers.validate("INSPECTION_QUOTE", null, BigDecimal.TEN, true, visit));
    assertThrows(IllegalArgumentException.class, () -> PartnerOffers.validate("FIXED_PRICE", null, BigDecimal.TEN, true,
        new PartnerOffers.Details(null, new BigDecimal("5000.01"), null, null, null, null, null)));
    assertThrows(IllegalArgumentException.class, () -> PartnerOffers.validate("FIXED_PRICE", null, BigDecimal.TEN, true,
        new PartnerOffers.Details(null, null, 4, null, null, null, null)));
    assertThrows(IllegalArgumentException.class, () -> PartnerOffers.validate("FIXED_PRICE", null, BigDecimal.TEN, true,
        new PartnerOffers.Details(null, null, null, null, "x".repeat(501), null, null)));
    assertThrows(IllegalArgumentException.class, () -> PartnerOffers.validate("FIXED_PRICE", null, BigDecimal.ZERO, true, PartnerOffers.Details.none()));
    assertEquals(BigDecimal.ZERO, PartnerOffers.validate("INSPECTION_QUOTE", null, BigDecimal.ZERO, true, model("CUSTOM_QUOTE")).visitCharge());
    assertEquals("ok", PartnerOffers.validate("FIXED_PRICE", null, BigDecimal.TEN, true,
        new PartnerOffers.Details(null, null, null, null, "  ok  ", null, null)).notes());
  }
}
