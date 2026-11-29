package com.narayanix.dialoo.service;

import static com.narayanix.dialoo.service.ServiceAreaService.Status.*;
import static org.junit.jupiter.api.Assertions.*;

import org.junit.jupiter.api.Test;

/** The decision table behind /serviceability and the booking re-check. */
class ServiceAreaClassifyTest {
  @Test void outsideCoverageWinsOverEverything() {
    assertEquals(OUTSIDE_COVERAGE, ServiceAreaService.classify(false, false, 0, 0));
    assertEquals(OUTSIDE_COVERAGE, ServiceAreaService.classify(false, true, 9, 9));
  }
  @Test void areaLevelCheckIsServiceableEvenWithNoPartnerOnline() {
    // "Do not assume a location is unsupported merely because no partner is currently online."
    assertEquals(SERVICEABLE, ServiceAreaService.classify(true, false, 0, 0));
  }
  @Test void categoryWithNoApprovedPartnerIsUnavailable() {
    assertEquals(CATEGORY_UNAVAILABLE, ServiceAreaService.classify(true, true, 0, 0));
  }
  @Test void approvedPartnersButNoneOnlineIsNotUnsupported() {
    assertEquals(NO_PARTNERS_AVAILABLE, ServiceAreaService.classify(true, true, 4, 0));
  }
  @Test void partnersOnlineIsServiceable() {
    assertEquals(SERVICEABLE, ServiceAreaService.classify(true, true, 4, 2));
  }
}
