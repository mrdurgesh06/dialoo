package com.narayanix.dialoo.service;

import java.util.UUID;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;

import static org.junit.jupiter.api.Assertions.*;

/** A verified mobile sets a new password, revokes old sessions, and never touches disabled or unknown accounts. */
@EnabledIfEnvironmentVariable(named = "DIALOO_TEST_MYSQL_URL", matches = "jdbc:mysql://127\\.0\\.0\\.1:33306/dialoo_r13_[a-z0-9_]+")
class PasswordResetMySqlTest {
  private static JdbcTemplate db;
  private static final BCryptPasswordEncoder encoder = new BCryptPasswordEncoder(4);

  @BeforeAll static void migrate() {
    var source = new DriverManagerDataSource(System.getenv("DIALOO_TEST_MYSQL_URL"),
        System.getenv("DIALOO_TEST_MYSQL_USER"), System.getenv("DIALOO_TEST_MYSQL_PASSWORD"));
    Flyway.configure().dataSource(source).locations("classpath:db/migration").load().migrate();
    db = new JdbcTemplate(source);
  }

  private static String phone() { return "9" + String.format("%09d", Math.floorMod(UUID.randomUUID().getMostSignificantBits(), 1_000_000_000L)); }

  private long user(String phone, String passwordHash, boolean enabled) {
    db.update("INSERT INTO users(full_name,phone,password_hash,role,enabled) VALUES('Fixture Person',?,?,'CUSTOMER',?)", phone, passwordHash, enabled);
    return db.queryForObject("SELECT id FROM users WHERE phone=?", Long.class, phone);
  }

  @Test void setsPasswordForOtpOnlyAccountAndRevokesSessions() {
    String mobile = phone();
    long id = user(mobile, null, true);
    db.update("INSERT INTO refresh_tokens(user_id,token_hash,expires_at) VALUES(?,?,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 1 DAY))", id, UUID.randomUUID().toString());

    long changed = new PasswordResetService(db, encoder).resetForVerifiedMobile(mobile, "NewSecret123");

    assertEquals(id, changed);
    String hash = db.queryForObject("SELECT password_hash FROM users WHERE id=?", String.class, id);
    assertTrue(encoder.matches("NewSecret123", hash));
    assertEquals(0, db.queryForObject("SELECT COUNT(*) FROM refresh_tokens WHERE user_id=? AND revoked_at IS NULL", Integer.class, id));
  }

  @Test void matchesStoredPhoneWithCountryCode() {
    String mobile = phone();
    long id = user("+91" + mobile, encoder.encode("OldSecret123"), true);
    assertEquals(id, new PasswordResetService(db, encoder).resetForVerifiedMobile("91" + mobile, "NewSecret123"));
  }

  @Test void refusesDisabledAndUnknownAccounts() {
    String disabled = phone();
    long id = user(disabled, encoder.encode("OldSecret123"), false);
    var service = new PasswordResetService(db, encoder);
    assertThrows(IllegalArgumentException.class, () -> service.resetForVerifiedMobile(disabled, "NewSecret123"));
    assertTrue(encoder.matches("OldSecret123", db.queryForObject("SELECT password_hash FROM users WHERE id=?", String.class, id)));
    assertThrows(IllegalArgumentException.class, () -> service.resetForVerifiedMobile(phone(), "NewSecret123"));
  }
}
