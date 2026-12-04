package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.CurrentUser;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.sql.Time;
import java.time.LocalTime;
import java.util.List;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class PartnerScheduleController {
  public record Day(@Min(1) @Max(7) int weekday,
      @Pattern(regexp="(?:[01][0-9]|2[0-3]):[0-5][0-9]") String opens,
      @Pattern(regexp="(?:[01][0-9]|2[0-3]):[0-5][0-9]") String closes) {}
  public record Schedule(@NotNull @Size(min=7,max=7) List<@NotNull @Valid Day> days) {}
  private final JdbcTemplate db;
  private final CurrentUser me;

  public PartnerScheduleController(JdbcTemplate db, CurrentUser me) {
    this.db=db;
    this.me=me;
  }

  @GetMapping("/provider/schedule")
  public List<Day> mine(Authentication auth) {
    return read(db.queryForObject("SELECT id FROM providers WHERE user_id=?",Long.class,me.id(auth)));
  }

  @GetMapping("/providers/{id}/schedule")
  public List<Day> published(@PathVariable long id) {
    if (db.queryForList("SELECT id FROM v_provider_search WHERE id=?",Long.class,id).isEmpty()) return List.of();
    return read(id);
  }

  @PutMapping("/provider/schedule")
  @Transactional
  public List<Day> save(@Valid @RequestBody Schedule input,Authentication auth) {
    validate(input.days());
    long provider=db.queryForObject("SELECT id FROM providers WHERE user_id=? FOR UPDATE",Long.class,me.id(auth));
    for (Day day : input.days()) {
      db.update("""
          INSERT INTO partner_weekly_schedule(provider_id,weekday,opens_at,closes_at) VALUES(?,?,?,?)
          ON DUPLICATE KEY UPDATE opens_at=VALUES(opens_at),closes_at=VALUES(closes_at)
          """,provider,day.weekday(),sqlTime(day.opens()),sqlTime(day.closes()));
    }
    return read(provider);
  }

  private List<Day> read(long provider) {
    return db.query("""
        SELECT weekday,TIME_FORMAT(opens_at,'%H:%i') AS opens,TIME_FORMAT(closes_at,'%H:%i') AS closes
        FROM partner_weekly_schedule WHERE provider_id=? ORDER BY weekday
        """, (row,index)->new Day(row.getInt("weekday"),row.getString("opens"),row.getString("closes")),provider);
  }

  static void validate(List<Day> days) {
    if (days.size()!=7 || days.stream().map(Day::weekday).distinct().count()!=7) {
      throw new IllegalArgumentException("Provide each weekday once.");
    }
    for (Day day : days) {
      if (day.opens()==null && day.closes()==null) continue;
      if (day.opens()==null || day.closes()==null || !LocalTime.parse(day.opens()).isBefore(LocalTime.parse(day.closes()))) {
        throw new IllegalArgumentException("Closing time must be after opening time on the same day.");
      }
    }
  }

  private static Time sqlTime(String value) {
    return value==null ? null : Time.valueOf(LocalTime.parse(value));
  }
}
