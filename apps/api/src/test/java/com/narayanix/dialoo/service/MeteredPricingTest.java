package com.narayanix.dialoo.service;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class MeteredPricingTest {
  @Test void takesHourlyMinimumAndRoundsUpOnce() {
    var basis = PricingService.basis("HOURLY",new BigDecimal("120.00"),22,31,15,null,null);
    assertEquals(45,basis.minutes());
    assertEquals(new BigDecimal("90.00"),PricingService.amount(basis));
  }

  @Test void roundsUnitTotalAndBindsBasisEvenWhenTotalMatches() {
    var units = PricingService.basis("UNIT_BASED",new BigDecimal("9.99"),0,0,0,"m²",new BigDecimal("1.50"));
    assertEquals(new BigDecimal("14.99"),PricingService.amount(units));
    var hourly = PricingService.basis("HOURLY",new BigDecimal("14.99"),60,1,1,null,null);
    assertNotEquals(PricingService.quoteSubject(1,2,3L,quote(units)),PricingService.quoteSubject(1,2,3L,quote(hourly)));
  }

  @Test void rejectsUnsupportedAndOverflowingPolicies() {
    assertThrows(IllegalArgumentException.class, () -> PricingService.basis("HOURLY",BigDecimal.ONE,10080,10080,71,null,null));
    assertThrows(IllegalArgumentException.class, () -> PricingService.amount(
        PricingService.basis("UNIT_BASED",new BigDecimal("99999999.99"),0,0,0,"unit",BigDecimal.TWO)));
  }

  @Test void bindsLocationExceptionIdentityEvenWhenTotalsMatch() {
    var amount=new BigDecimal("100.00");
    var plain=new PricingService.Quote(amount,BigDecimal.ZERO,BigDecimal.ZERO,BigDecimal.ZERO,amount,null,null,1L,1L);
    var scoped=new PricingService.Quote(amount,BigDecimal.ZERO,BigDecimal.ZERO,BigDecimal.ZERO,amount,null,null,1L,1L,null,null,null,null,31L);
    assertNotEquals(PricingService.quoteSubject(1,2,3L,plain),PricingService.quoteSubject(1,2,3L,scoped));
  }

  private static PricingService.Quote quote(PricingService.Basis basis) {
    var amount = PricingService.amount(basis);
    return new PricingService.Quote(amount,BigDecimal.ZERO,BigDecimal.ZERO,BigDecimal.ZERO,amount,null,null,1L,1L,basis,null,null,null);
  }
}
