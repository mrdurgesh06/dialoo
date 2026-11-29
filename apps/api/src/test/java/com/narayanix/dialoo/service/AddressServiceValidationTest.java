package com.narayanix.dialoo.service;

import static org.junit.jupiter.api.Assertions.*;

import org.junit.jupiter.api.Test;

/** Server-side validation of an address draft (the client validates too, but is never trusted). */
class AddressServiceValidationTest {
  private static AddressService.Draft draft(String label, String line, Double lat, Double lng, String pin, String phone, String custom) {
    return new AddressService.Draft(label, custom, line, null, lat, lng, null, null, null, null, null, null, null, null, pin, "India", "Ravi", phone, "  Blue gate  ");
  }

  @Test void ruralAddressWithoutHouseNumberIsAccepted() {
    AddressService.Draft v = AddressService.validate(draft("HOME", "Near canal, Village Rampur, Budaun", 28.04, 79.12, "243601", "98765 43210", null));
    assertNull(v.houseNo());
    assertEquals("9876543210", v.contactPhone());
    assertEquals("Blue gate", v.partnerInstructions());
  }
  @Test void customLabelIsKeptOnlyForOther() {
    assertEquals("Parents' Home", AddressService.validate(draft("OTHER", "12 Main Road, Sahaswan", null, null, null, null, "Parents' Home")).customLabel());
    assertNull(AddressService.validate(draft("HOME", "12 Main Road, Sahaswan", null, null, null, null, "Parents' Home")).customLabel());
  }
  @Test void rejectsBadInput() {
    assertThrows(IllegalArgumentException.class, () -> AddressService.validate(draft("HOME", "x", null, null, null, null, null)));                       // too short
    assertThrows(IllegalArgumentException.class, () -> AddressService.validate(draft("HOME", "12 Main Road", 28.0, null, null, null, null)));             // one coordinate
    assertThrows(IllegalArgumentException.class, () -> AddressService.validate(draft("HOME", "12 Main Road", 95.0, 79.0, null, null, null)));            // out of range
    assertThrows(IllegalArgumentException.class, () -> AddressService.validate(draft("HOME", "12 Main Road", null, null, "01234", null, null)));         // PIN
    assertThrows(IllegalArgumentException.class, () -> AddressService.validate(draft("HOME", "12 Main Road", null, null, null, "12345", null)));         // phone
    assertThrows(IllegalArgumentException.class, () -> AddressService.validate(draft("OFFICEX", "12 Main Road", null, null, null, null, null)));         // label
  }
  @Test void legacyLabelsStillWork() {
    for (String l : new String[]{"HOME", "OFFICE", "FARM", "SHOP", "OTHER"}) assertEquals(l, AddressService.validate(draft(l, "12 Main Road, Sahaswan", null, null, null, null, null)).label());
  }
}
