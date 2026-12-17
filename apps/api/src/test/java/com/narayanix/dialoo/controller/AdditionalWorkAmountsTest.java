package com.narayanix.dialoo.controller;

import java.math.BigDecimal;
import java.util.List;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class AdditionalWorkAmountsTest {
  @Test void multipliesAndRoundsEachLineBeforeSumming() {
    var labour = new AdditionalWorkController.Item("LABOUR","Repair",new BigDecimal("1.50"),new BigDecimal("10.01"));
    var material = new AdditionalWorkController.Item("MATERIAL","Part",new BigDecimal("2"),new BigDecimal("2.35"));
    assertEquals(new BigDecimal("19.72"),AdditionalWorkController.amount(List.of(labour, material)));
  }

  @Test void allocatesTheOriginalDiscountToServiceBeforeTravel() {
    var service=new BigDecimal("100.00");
    var travel=new BigDecimal("20.00");
    assertEquals(new BigDecimal("75.00"),AdditionalWorkController.reductionComponentBase("SERVICE",service,travel,new BigDecimal("25.00")));
    assertEquals(new BigDecimal("20.00"),AdditionalWorkController.reductionComponentBase("TRAVEL",service,travel,new BigDecimal("25.00")));
    assertEquals(new BigDecimal("10.00"),AdditionalWorkController.reductionComponentBase("TRAVEL",service,travel,new BigDecimal("110.00")));
  }

  @Test void boundsTheAuthorizedTotalToTheBookingColumn() {
    assertEquals(new BigDecimal("125.50"), AdditionalWorkController.checkedTotal(new BigDecimal("100.00"),new BigDecimal("25.50")));
    assertThrows(IllegalArgumentException.class, () -> AdditionalWorkController.checkedTotal(new BigDecimal("99999999.99"),new BigDecimal("0.01")));
    assertThrows(IllegalArgumentException.class, () -> AdditionalWorkController.checkedTotal(BigDecimal.ONE,BigDecimal.ZERO));
  }
}
