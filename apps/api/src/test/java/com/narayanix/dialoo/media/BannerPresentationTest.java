package com.narayanix.dialoo.media;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

class BannerPresentationTest {
  @Test void rejectsUnsafeExternalTargets() {
    for (String target : new String[] {
        "javascript:alert(1)", "http://example.com", "https://user@example.com",
        "https://127.0.0.1", "https://test.local", "https://example.com:8080",
        "https://example.com/\nother"
    }) {
      assertFalse(settings("EXTERNAL", target).isTargetValid(), target);
    }
    assertTrue(settings("EXTERNAL", "https://www.example.com/promotions?q=a").isTargetValid());
  }

  @Test void validatesTargetsForEachAction() {
    assertTrue(settings("CATEGORY", "home-repair").isTargetValid());
    assertFalse(settings("CATEGORY", "../admin").isTargetValid());
    assertTrue(settings("COUPON", "SAVE50").isTargetValid());
    assertFalse(settings("COUPON", "SAVE 50").isTargetValid());
    assertTrue(settings("SERVICE", "प्लंबर").isTargetValid());
    assertTrue(settings("OFFER", null).isTargetValid());
    assertFalse(settings("OFFER", "unused").isTargetValid());
  }

  @Test void roundTripsLocalizedPresentation() throws Exception {
    ObjectMapper mapper = new ObjectMapper();
    BannerPresentation original = settings("NONE", null);
    String encoded = mapper.writeValueAsString(original);
    assertFalse(encoded.contains("targetValid"));
    assertEquals(original, mapper.readValue(encoded, BannerPresentation.class));
  }

  private static BannerPresentation settings(String action, String target) {
    return new BannerPresentation("ऑफ़र", "सेवाएँ", "देखें", "BOTH", "OVERLAY",
        "#164ecb", "#FFFFFF", "#1D4ED8", action, target);
  }
}
