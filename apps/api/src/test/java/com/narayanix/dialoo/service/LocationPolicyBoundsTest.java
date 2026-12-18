package com.narayanix.dialoo.service;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class LocationPolicyBoundsTest {
  @Test void checksLimitsWithoutRepricingThePartnerOffer() {
    var policy=new PricingService.LocationPolicy(1L,7L,"CITY",BigDecimal.TEN,null,
        new BigDecimal("20.00"),BigDecimal.ZERO,false,null,null,null,null);
    assertTrue(PricingService.withinLocationBounds(BigDecimal.TEN,policy));
    assertTrue(PricingService.withinLocationBounds(new BigDecimal("20.00"),policy));
    assertFalse(PricingService.withinLocationBounds(new BigDecimal("20.01"),policy));
    assertTrue(PricingService.withinLocationBounds(new BigDecimal("20.01"),null));
  }
}
