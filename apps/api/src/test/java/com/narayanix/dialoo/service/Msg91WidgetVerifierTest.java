package com.narayanix.dialoo.service;

import static org.junit.jupiter.api.Assertions.*;

import com.narayanix.dialoo.service.Msg91WidgetVerifier.Platform;
import org.junit.jupiter.api.Test;

class Msg91WidgetVerifierTest {
  private static Msg91WidgetVerifier v(String webId, String webTok, String mobId, String mobTok, String legId, String legTok, String key) {
    return new Msg91WidgetVerifier(webId, webTok, mobId, mobTok, legId, legTok, key);
  }

  @Test void webAndMobileUseTheirOwnWidgets() {
    var x = v("W1", "WT", "M1", "MT", "", "", "key");
    assertTrue(x.enabled(Platform.WEB));
    assertTrue(x.enabled(Platform.MOBILE));
    assertEquals("W1", x.widgetId(Platform.WEB));
    assertEquals("WT", x.tokenAuth(Platform.WEB));
    assertEquals("M1", x.widgetId(Platform.MOBILE));
    assertEquals("MT", x.tokenAuth(Platform.MOBILE));
  }

  @Test void legacyVariablesActAsTheWebWidgetAndMobileReusesIt() {
    var x = v("", "", "", "", "OLD", "OLDT", "key");
    assertEquals("OLD", x.widgetId(Platform.WEB));
    assertEquals("OLD", x.widgetId(Platform.MOBILE));
    assertEquals("OLDT", x.tokenAuth(Platform.MOBILE));
  }

  @Test void newWebVariablesWinOverLegacy() {
    var x = v("W1", "WT", "", "", "OLD", "OLDT", "key");
    assertEquals("W1", x.widgetId(Platform.WEB));
    assertEquals("W1", x.widgetId(Platform.MOBILE)); // mobile not configured -> web pair
  }

  @Test void halfConfiguredPairDoesNotMixWidgetAndToken() {
    var x = v("W1", "", "M1", "", "", "", "key"); // tokens missing
    assertFalse(x.enabled(Platform.WEB));
    assertFalse(x.enabled(Platform.MOBILE));
    assertFalse(x.anyEnabled());
  }

  @Test void authKeyIsRequired() {
    var x = v("W1", "WT", "M1", "MT", "", "", "  ");
    assertFalse(x.enabled(Platform.WEB));
    assertFalse(x.enabled(Platform.MOBILE));
    assertFalse(x.anyEnabled());
  }

  @Test void mobileOnlyConfigDoesNotEnableWeb() {
    var x = v("", "", "M1", "MT", "", "", "key");
    assertFalse(x.enabled(Platform.WEB));
    assertTrue(x.enabled(Platform.MOBILE));
    assertTrue(x.anyEnabled());
  }

  @Test void platformParsing() {
    assertEquals(Platform.WEB, Platform.of(null));
    assertEquals(Platform.WEB, Platform.of(""));
    assertEquals(Platform.WEB, Platform.of("web"));
    assertEquals(Platform.MOBILE, Platform.of("mobile"));
    assertEquals(Platform.MOBILE, Platform.of(" Mobile "));
    assertEquals(Platform.MOBILE, Platform.of("android"));
  }
}
