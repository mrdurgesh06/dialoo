package com.narayanix.dialoo.controller;

import static org.junit.jupiter.api.Assertions.*;
import java.math.BigDecimal;
import java.util.List;
import org.junit.jupiter.api.Test;

class InspectionAmountsTest {
  private static List<InspectionQuotationController.Line> lines() {
    return List.of(new InspectionQuotationController.Line(
        new AdditionalWorkController.Item("LABOUR","Repair",new BigDecimal("2.00"),new BigDecimal("25.00")),"unit"));
  }

  @Test void separateFeeAndCreditedFeeRespectOriginalAmount() {
    var fee = new BigDecimal("80.00");
    var discount = new BigDecimal("5.00");
    assertEquals(new BigDecimal("125.00"),InspectionQuotationController.totals(lines(),discount,fee,false).payable());
    var credited = InspectionQuotationController.totals(lines(),discount,fee,true);
    assertEquals(new BigDecimal("45.00"),credited.credit());
    assertEquals(fee,credited.payable());
  }

  @Test void rejectsExcessiveDiscountAndRoundsTimeToAgreedIncrement() {
    assertThrows(IllegalArgumentException.class,() ->
        InspectionQuotationController.totals(lines(),new BigDecimal("51.00"),BigDecimal.ZERO,true));
    assertEquals(45,AdditionalWorkController.billableMinutes(31,15));
    assertThrows(IllegalArgumentException.class,() -> AdditionalWorkController.billableMinutes(10080,71));
  }
}
