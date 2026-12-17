package com.narayanix.dialoo.controller;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class ApprovedReductionTest {
  @Test void neverAuthorizesNegativePayable() {
    BigDecimal original = new BigDecimal("100.25");
    assertEquals(new BigDecimal("0.00"),AdditionalWorkController.authorizedTotal(original,new BigDecimal("-100.25")));
    assertEquals(new BigDecimal("99.99"),AdditionalWorkController.authorizedTotal(original,new BigDecimal("-0.26")));
    assertThrows(IllegalArgumentException.class,
        () -> AdditionalWorkController.authorizedTotal(original,new BigDecimal("-100.26")));
  }
}
