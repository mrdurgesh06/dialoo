package com.narayanix.dialoo.service;

import static org.junit.jupiter.api.Assertions.*;
import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class BookingTaxTest {
  private static BigDecimal n(String value) { return new BigDecimal(value); }

  @Test void inclusiveAndExclusiveReconcileWithDifferentCouponBases() {
    var inclusive=BookingTax.split(n("118.00"),n("23.60"),n("11.80"),"INCLUSIVE",n("18"));
    assertEquals(n("100.00"),inclusive.labour());
    assertEquals(n("20.00"),inclusive.travel());
    assertEquals(n("10.00"),inclusive.discount());
    assertEquals(n("19.80"),inclusive.tax());
    assertEquals(n("129.80"),inclusive.payable());
    assertEquals(n("129.80"),BookingTax.split(n("100.00"),n("20.00"),n("10.00"),"EXCLUSIVE",n("18")).payable());
  }

  @Test void additionalWorkInclusiveLineRoundingReconcilesToApprovedAmount() {
    var first=BookingTax.split(n("0.03"),BigDecimal.ZERO,BigDecimal.ZERO,"INCLUSIVE",n("18"));
    var total=BookingTax.split(n("0.06"),BigDecimal.ZERO,BigDecimal.ZERO,"INCLUSIVE",n("18"));
    assertEquals(n("0.03"),first.labour());
    assertEquals(n("0.02"),total.labour().subtract(first.labour()));
    assertEquals(n("0.01"),total.tax());
    assertEquals(n("0.06"),total.labour().add(total.tax()));
  }

  @Test void inspectionCreditIsAppliedBeforeTaxingTheRemainingRepair() {
    for (var mode : new String[]{"INCLUSIVE", "EXCLUSIVE"}) {
      var amount = "INCLUSIVE".equals(mode) ? n("118.00") : n("100.00");
      var parts = BookingTax.split(amount, BigDecimal.ZERO, BigDecimal.ZERO, mode, n("18"));
      var repair = BookingTax.inspectionRepair(parts, n("40.00"), n("18"));
      assertEquals(n("40.00"), repair.credit());
      assertEquals(n("10.80"), repair.tax());
      assertEquals(n("70.80"), repair.payable());
      assertEquals(n("0.00"), BookingTax.inspectionRepair(parts, n("120.00"), n("18")).payable());
    }
  }

  @Test void reductionsConvergeAndCannotCrossTheSnapshotBase() {
    assertEquals(n("-0.01"),BookingTax.reductionTax(n("0.06"),n("0.01"),n("0"),n("0.05"),n("18")));
    assertEquals(n("0.00"),BookingTax.reductionTax(n("0.06"),n("0.01"),n("0.05"),n("0.01"),n("18")));
    assertThrows(IllegalArgumentException.class,() ->
        BookingTax.reductionTax(n("0.06"),n("0.01"),n("0.05"),n("0.02"),n("18")));
  }
}
