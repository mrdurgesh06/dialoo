package com.narayanix.dialoo.service;

import static org.junit.jupiter.api.Assertions.*;

import java.math.BigDecimal;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.server.ResponseStatusException;

class CheckoutPricingTest {
  private final BigDecimal listedRate = new BigDecimal("129.00");

  private final JdbcTemplate db = new JdbcTemplate() {
    @Override
    public <T> T queryForObject(String sql, Class<T> type, Object... args) {
      assertArrayEquals(new Object[]{7L}, args);
      return type.cast(new BigDecimal("499.00"));
    }

    @Override
    @SuppressWarnings("unchecked")
    public <T> List<T> query(String sql, org.springframework.jdbc.core.RowMapper<T> mapper, Object... args) {
      assertEquals(7L, args[0]);
      return args[1].equals(3L) ? List.of((T) new PricingService.OfferRate(listedRate, 2, 3)) : List.of();
    }
  };
  private final PricingService pricing = new PricingService(db, null);
  private final JwtService jwt = new JwtService("test-only-secret-for-checkout-proof-validation", 30);
  private final BookingService bookings = new BookingService(db, null, null, pricing, null, null, null, null, jwt);

  @Test
  void providerServiceRateWinsOverGeneralVisit() {
    var quote = pricing.quote(7L, 3L, 4L, null);
    assertEquals(listedRate, quote.serviceAmount());
    assertEquals(2L, quote.offerVersion());
    assertEquals(3L, quote.policyVersion());
    assertEquals(0, quote.visitFee().signum());
    assertEquals(0, quote.taxAmount().signum());
    assertEquals(listedRate, quote.total());
    assertEquals(new BigDecimal("499.00"), pricing.quote(7L, null, 4L, null).total());
    assertThrows(IllegalArgumentException.class, () -> pricing.quote(7L, 99L, 4L, null));
  }

  @Test
  void proofMatchesCustomerProviderServiceAndCurrentAmounts() {
    var quote = pricing.quote(7L, 3L, 4L, null);
    String subject = PricingService.quoteSubject(4L, 7L, 3L, quote);
    var request = request(7L, 3L, jwt.createChallenge(subject, PricingService.QUOTE_TYPE, 300));
    assertDoesNotThrow(() -> bookings.validateQuote(request, 4L, quote));
    assertThrows(ResponseStatusException.class, () -> bookings.validateQuote(request, 9L, quote));
    assertThrows(ResponseStatusException.class, () -> bookings.validateQuote(request(8L, 3L, request.quoteToken()), 4L, quote));
    assertThrows(ResponseStatusException.class, () -> bookings.validateQuote(request(7L, null, request.quoteToken()), 4L, quote));
    assertThrows(ResponseStatusException.class, () -> bookings.validateQuote(request, 4L, pricing.quote(7L, null, 4L, null)));
    var expired = request(7L, 3L, jwt.createChallenge(subject, PricingService.QUOTE_TYPE, -5));
    assertEquals(409, assertThrows(ResponseStatusException.class, () -> bookings.validateQuote(expired, 4L, quote)).getStatusCode().value());
  }

  @Test
  void samePriceWithNewPolicyVersionRequiresConfirmation() {
    var quote = pricing.quote(7L, 3L, 4L, null);
    String proof = jwt.createChallenge(PricingService.quoteSubject(4L, 7L, 3L, quote), PricingService.QUOTE_TYPE, 300);
    var updated = new PricingService.Quote(quote.serviceAmount(), quote.visitFee(), quote.taxAmount(), quote.discount(),
      quote.total(), quote.couponCode(), quote.couponMessage(), quote.offerVersion(), quote.policyVersion() + 1);
    assertEquals(409, assertThrows(ResponseStatusException.class,
      () -> bookings.validateQuote(request(7L, 3L, proof), 4L, updated)).getStatusCode().value());
  }

  @Test
  void finalAmountCannotOverrideTheAgreedAmount() {
    var agreed = new BigDecimal("184.45");
    assertDoesNotThrow(() -> BookingService.validateFinalAmount(null, agreed));
    assertDoesNotThrow(() -> BookingService.validateFinalAmount(new BigDecimal("184.450"), agreed));
    assertThrows(IllegalArgumentException.class, () -> BookingService.validateFinalAmount(new BigDecimal("100"), agreed));
    assertThrows(IllegalArgumentException.class, () -> BookingService.validateFinalAmount(new BigDecimal("200"), agreed));
  }

  private static BookingService.CreateRequest request(long provider, Long service, String token) {
    return new BookingService.CreateRequest(provider, service, "Address", null, null, null, null,
      null, null, null, null, null, null, null, null, null, null, null, null, false, null, token);
  }
}
