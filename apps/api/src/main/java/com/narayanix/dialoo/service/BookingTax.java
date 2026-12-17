package com.narayanix.dialoo.service;

import java.math.BigDecimal;
import java.math.RoundingMode;

public final class BookingTax {
  private static final BigDecimal HUNDRED = BigDecimal.valueOf(100);
  private BookingTax() {}

  public record Split(BigDecimal labour,BigDecimal travel,BigDecimal discount,BigDecimal tax,BigDecimal payable) {}

  public static BigDecimal netTax(BigDecimal net,BigDecimal rate) {
    return net.multiply(rate).divide(HUNDRED,2,RoundingMode.HALF_UP);
  }

  private static BigDecimal includedTax(BigDecimal gross,BigDecimal rate) {
    return gross.multiply(rate).divide(HUNDRED.add(rate),2,RoundingMode.HALF_UP);
  }

  public static Split split(BigDecimal service,BigDecimal travel,BigDecimal discount,String mode,BigDecimal rate) {
    BigDecimal gross=service.add(travel);
    BigDecimal after=gross.subtract(discount);
    if (rate==null || "NONE".equals(mode)) return new Split(service,travel,discount,BigDecimal.ZERO,after);
    if ("EXCLUSIVE".equals(mode)) {
      BigDecimal tax=netTax(after,rate);
      return new Split(service,travel,discount,tax,after.add(tax));
    }
    BigDecimal taxBefore=includedTax(gross,rate);
    BigDecimal taxAfter=includedTax(after,rate);
    BigDecimal labourTax=includedTax(service,rate);
    return new Split(service.subtract(labourTax),travel.subtract(taxBefore.subtract(labourTax)),
        discount.subtract(taxBefore.subtract(taxAfter)),taxAfter,after);
  }

  public record Repair(BigDecimal credit,BigDecimal tax,BigDecimal payable) {}

  public static Repair inspectionRepair(Split split,BigDecimal eligibleCredit,BigDecimal rate) {
    BigDecimal repairNet=split.labour().add(split.travel()).subtract(split.discount());
    BigDecimal credit=eligibleCredit.min(repairNet);
    BigDecimal remaining=repairNet.subtract(credit);
    // Keep the booked tax rounding when no credit applies. Tax the remaining repair base once.
    BigDecimal tax=rate==null || credit.signum()==0 ? split.tax() : netTax(remaining,rate).min(split.tax());
    return new Repair(credit,tax,remaining.add(tax));
  }

  /** Delta from the remaining eligible original base; repeated reductions converge to zero tax. */
  public static BigDecimal reductionTax(BigDecimal originalBase,BigDecimal originalTax,
      BigDecimal reducedBefore,BigDecimal reduction,BigDecimal rate) {
    BigDecimal before=originalBase.subtract(reducedBefore);
    BigDecimal after=before.subtract(reduction);
    if (reduction.signum()<=0 || after.signum()<0) throw new IllegalArgumentException("Reduction exceeds the eligible original charge balance.");
    BigDecimal allocatedBefore=reducedBefore.signum()==0 ? originalTax : netTax(before,rate).min(originalTax);
    return netTax(after,rate).min(allocatedBefore).subtract(allocatedBefore);
  }
}
