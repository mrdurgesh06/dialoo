package com.narayanix.dialoo.service;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class ComplaintServiceTest {
  @Test void complaintLifecycleRequiresResolutionBeforeClosureAndPermitsReopening() {
    assertTrue(ComplaintService.validTransition("OPEN", "UNDER_REVIEW"));
    assertTrue(ComplaintService.validTransition("OPEN", "RESOLVED"));
    assertFalse(ComplaintService.validTransition("OPEN", "CLOSED"));
    assertTrue(ComplaintService.validTransition("RESOLVED", "CLOSED"));
    assertTrue(ComplaintService.validTransition("CLOSED", "REOPENED"));
    assertFalse(ComplaintService.validTransition("CLOSED", "AWAITING_PARTNER"));
  }
}
