package com.narayanix.dialoo.controller;

import java.util.ArrayList;
import java.util.stream.IntStream;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class PartnerScheduleTest {
  private ArrayList<PartnerScheduleController.Day> week() {
    return new ArrayList<>(IntStream.rangeClosed(1,7)
        .mapToObj(day->new PartnerScheduleController.Day(day,null,null)).toList());
  }

  @Test void storesClosedDaysAndRejectsOvernightOrDuplicateDays() {
    var schedule=week();
    schedule.set(0,new PartnerScheduleController.Day(1,"09:00","18:00"));
    assertDoesNotThrow(()->PartnerScheduleController.validate(schedule));
    schedule.set(0,new PartnerScheduleController.Day(1,"18:00","08:00"));
    assertThrows(IllegalArgumentException.class,()->PartnerScheduleController.validate(schedule));
    schedule.set(0,new PartnerScheduleController.Day(2,null,null));
    assertThrows(IllegalArgumentException.class,()->PartnerScheduleController.validate(schedule));
  }
}
