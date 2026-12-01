package com.narayanix.dialoo.service;

import static org.junit.jupiter.api.Assertions.*;

import org.junit.jupiter.api.Test;

class PushTemplatesTest {
  @Test void hindiAndEnglishCustomerArrival() {
    assertEquals("Your partner has arrived.", PushTemplates.find("PROVIDER_ARRIVED", "USER", "en").body());
    assertEquals("आपका पार्टनर पहुँच गया है।", PushTemplates.find("PROVIDER_ARRIVED", "USER", "hi").body());
  }
  @Test void unknownLanguageFallsBackToEnglish() { assertEquals("Your service has been completed.", PushTemplates.find("BOOKING_COMPLETED", "USER", "fr").body()); }
  @Test void unknownTypeHasNoTemplate() { assertNull(PushTemplates.find("BOOKING_PAID", "USER", "en")); }
  @Test void arrivalOpensStartCodeSectionAndNothingSensitiveIsInTexts() {
    assertEquals("BOOKING_START_CODE", PushTemplates.targetScreen("PROVIDER_ARRIVED", "USER"));
    assertFalse(PushTemplates.find("PROVIDER_ARRIVED", "USER", "en").body().toLowerCase().contains("code"));
  }
}
