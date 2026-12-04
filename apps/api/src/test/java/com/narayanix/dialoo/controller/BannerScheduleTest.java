package com.narayanix.dialoo.controller;

import java.time.LocalDateTime;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

class BannerScheduleTest {
  private final LocalDateTime start = LocalDateTime.of(2026, 12, 3, 10, 0);

  @Test
  void allowsOpenEndedSchedules() {
    assertTrue(banner(null, null).isScheduleValid());
    assertTrue(banner(start, null).isScheduleValid());
    assertTrue(banner(null, start).isScheduleValid());
  }

  @Test
  void requiresEndAfterStart() {
    assertTrue(banner(start, start.plusSeconds(1)).isScheduleValid());
    assertFalse(banner(start, start).isScheduleValid());
    assertFalse(banner(start, start.minusSeconds(1)).isScheduleValid());
  }

  private AdminController.BannerReq banner(LocalDateTime startsAt, LocalDateTime endsAt) {
    return new AdminController.BannerReq("Offer", null, null, null, null, null, null,
        100, true, startsAt, endsAt, true, null);
  }
}
