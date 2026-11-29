package com.narayanix.dialoo.service;

import static org.junit.jupiter.api.Assertions.*;

import org.junit.jupiter.api.Test;

class AddressRulesTest {
  @Test void normalisesIndianMobileNumbers() {
    assertEquals("9876543210", AddressRules.normalizeMobile("9876543210"));
    assertEquals("9876543210", AddressRules.normalizeMobile("+91 98765-43210"));
    assertEquals("9876543210", AddressRules.normalizeMobile("919876543210"));
    assertEquals("9876543210", AddressRules.normalizeMobile("09876543210"));
  }
  @Test void rejectsInvalidMobileNumbers() {
    for (String bad : new String[]{null, "", "12345", "5876543210", "98765432101234", "abcdefghij", "0123456789"}) assertNull(AddressRules.normalizeMobile(bad), String.valueOf(bad));
  }
  @Test void pincodeMustBeSixDigitsNotStartingWithZero() {
    assertTrue(AddressRules.validPincode("243638"));
    for (String bad : new String[]{null, "", "12345", "1234567", "012345", "abcdef", "24 3638"}) assertFalse(AddressRules.validPincode(bad), String.valueOf(bad));
  }
  @Test void coordinatesAreBothOrNeitherAndInRange() {
    assertTrue(AddressRules.validCoordinates(null, null));
    assertTrue(AddressRules.validCoordinates(28.0, 79.1));
    assertFalse(AddressRules.validCoordinates(28.0, null));
    assertFalse(AddressRules.validCoordinates(null, 79.1));
    assertFalse(AddressRules.validCoordinates(91.0, 79.1));
    assertFalse(AddressRules.validCoordinates(28.0, 181.0));
    assertFalse(AddressRules.validCoordinates(Double.NaN, 79.1));
    assertFalse(AddressRules.validCoordinates(28.0, Double.POSITIVE_INFINITY));
  }
  @Test void cleanCollapsesWhitespaceAndDropsBlank() {
    assertEquals("Near old temple", AddressRules.clean("  Near   old\ttemple ", 120));
    assertNull(AddressRules.clean("   ", 10));
    assertEquals("abc", AddressRules.clean("abcdef", 3));
  }
  @Test void instructionsKeepLineBreaksButNotControlCharacters() {
    assertEquals("Call first\nBlue gate", AddressRules.cleanInstructions("Call first\nBlue gate\u0007", 300));
  }
  @Test void customLabelOnlyShownForOther() {
    assertEquals("Parents' Home", AddressRules.displayLabel("OTHER", "Parents' Home"));
    assertEquals("Other", AddressRules.displayLabel("OTHER", " "));
    assertEquals("Home", AddressRules.displayLabel("HOME", "ignored"));
    assertEquals("Office", AddressRules.displayLabel("office", null));
  }
  @Test void samePlaceIgnoresTinyDifferences() {
    assertTrue(AddressRules.samePlace(28.123456, 79.123456, 28.1234561, 79.1234559));
    assertFalse(AddressRules.samePlace(28.1234, 79.1234, 28.1244, 79.1234));
    assertTrue(AddressRules.samePlace(null, null, null, null));
    assertFalse(AddressRules.samePlace(null, null, 28.0, 79.0));
  }
}
