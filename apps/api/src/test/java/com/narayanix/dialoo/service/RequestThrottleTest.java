package com.narayanix.dialoo.service;

import static org.junit.jupiter.api.Assertions.*;

import org.junit.jupiter.api.Test;

class RequestThrottleTest {
  @Test void allowsUpToTheLimitThenRefusesUntilTheWindowPasses() {
    RequestThrottle t = new RequestThrottle(3, 60_000);
    t.check("u1", "slow down", 1_000); t.check("u1", "slow down", 2_000); t.check("u1", "slow down", 3_000);
    assertThrows(TooManyRequestsException.class, () -> t.check("u1", "slow down", 4_000));
    t.check("u1", "slow down", 62_000);   // the first hit has left the window
  }
  @Test void keysAreIndependent() {
    RequestThrottle t = new RequestThrottle(1, 60_000);
    t.check("u1", "x", 1_000); t.check("u2", "x", 1_000);
    assertThrows(TooManyRequestsException.class, () -> t.check("u1", "x", 1_500));
  }
}
