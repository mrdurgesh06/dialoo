package com.narayanix.dialoo.service;

import java.util.UUID;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;

import static org.junit.jupiter.api.Assertions.*;

/** Account deletion removes personal data, closes the partner listing and keeps booking records. */
@EnabledIfEnvironmentVariable(named = "DIALOO_TEST_MYSQL_URL", matches = "jdbc:mysql://127\\.0\\.0\\.1:33306/dialoo_r13_[a-z0-9_]+")
class AccountDeletionMySqlTest {
  private static JdbcTemplate db;

  @BeforeAll static void migrate() {
    var source = new DriverManagerDataSource(System.getenv("DIALOO_TEST_MYSQL_URL"),
        System.getenv("DIALOO_TEST_MYSQL_USER"), System.getenv("DIALOO_TEST_MYSQL_PASSWORD"));
    Flyway.configure().dataSource(source).locations("classpath:db/migration").load().migrate();
    db = new JdbcTemplate(source);
  }

  private long id(String sql, Object... args) { return db.queryForObject(sql, Long.class, args); }
  private int count(String sql, Object... args) { return db.queryForObject(sql, Integer.class, args); }

  private static String phone() { return "9" + String.format("%09d", Math.floorMod(UUID.randomUUID().getMostSignificantBits(), 1_000_000_000L)); }

  private long user(String role) {
    db.update("INSERT INTO users(full_name,phone,email,password_hash,role) VALUES('Fixture Person',?,?,'hash',?)",
        phone(), UUID.randomUUID() + "@example.test", role);
    return id("SELECT MAX(id) FROM users");
  }

  private long provider(long user) {
    long cat = id("SELECT id FROM categories ORDER BY id LIMIT 1");
    db.update("INSERT INTO providers(user_id,business_name,category_id,description,address,city,public_id,status,verified,available_now) VALUES(?,?,?,?,?,?,?,'APPROVED',TRUE,TRUE)",
        user, "Fixture Works", cat, "About us", "Shop 1, Fixture Road", "Lucknow", UUID.randomUUID().toString().replace("-", "").substring(0, 26));
    return id("SELECT id FROM providers WHERE user_id=?", user);
  }

  private long booking(long customer, long provider, String status) {
    db.update("INSERT INTO bookings(customer_id,provider_id,category_id,service_address,booking_code,status) VALUES(?,?,(SELECT category_id FROM providers WHERE id=?),'House 1, Fixture Lane',?,?)",
        customer, provider, provider, "T" + UUID.randomUUID().toString().replace("-", "").substring(0, 15), status);
    return id("SELECT MAX(id) FROM bookings");
  }

  @Test void customerDeletionRemovesPersonalDataAndKeepsBookings() {
    long partnerUser = user("CUSTOMER");
    long partner = provider(partnerUser);
    long customer = user("CUSTOMER");
    String oldPhone = db.queryForObject("SELECT phone FROM users WHERE id=?", String.class, customer);
    db.update("INSERT INTO customer_addresses(user_id,address_line) VALUES(?,'House 1, Fixture Lane')", customer);
    db.update("INSERT INTO favourite_providers(user_id,provider_id) VALUES(?,?)", customer, partner);
    db.update("INSERT INTO device_tokens(user_id,token) VALUES(?,?)", customer, UUID.randomUUID().toString());
    db.update("INSERT INTO notifications(user_id,type,title) VALUES(?,'TEST','Hello')", customer);
    long done = booking(customer, partner, "COMPLETED");
    long epoch = id("SELECT phone_epoch FROM users WHERE id=?", customer);

    new AccountDeletionService(db).delete(customer);

    var row = db.queryForMap("SELECT full_name,phone,email,password_hash,enabled,phone_epoch FROM users WHERE id=?", customer);
    assertEquals(AccountDeletionService.DELETED_NAME, row.get("full_name"));
    assertEquals("deleted-" + customer, row.get("phone"));
    assertNull(row.get("email"));
    assertNull(row.get("password_hash"));
    assertEquals(Boolean.FALSE, row.get("enabled"));
    assertEquals(epoch + 1, ((Number) row.get("phone_epoch")).longValue());
    for (String table : new String[]{"customer_addresses", "favourite_providers", "device_tokens", "notifications"}) {
      assertEquals(0, count("SELECT COUNT(*) FROM " + table + " WHERE user_id=?", customer), table);
    }
    assertEquals(1, count("SELECT COUNT(*) FROM bookings WHERE id=? AND customer_id=?", done, customer), "booking record is kept");
    assertEquals(1, count("SELECT COUNT(*) FROM mobile_token_fences WHERE mobile=?", OtpService.normalize(oldPhone)));
    // The number is free again for a brand-new account.
    db.update("INSERT INTO users(full_name,phone,password_hash) VALUES('New Person',?,NULL)", oldPhone);
  }

  @Test void partnerDeletionClosesTheListing() {
    long partnerUser = user("CUSTOMER");
    long partner = provider(partnerUser);
    db.update("INSERT INTO provider_live_location(provider_id,latitude,longitude,location_at,updated_at) VALUES(?,26.85,80.95,UTC_TIMESTAMP(),UTC_TIMESTAMP())", partner);

    new AccountDeletionService(db).delete(partnerUser);

    var p = db.queryForMap("SELECT status,available_now,verified,business_name,description,address FROM providers WHERE id=?", partner);
    assertEquals("DELETED", p.get("status"));
    assertEquals(Boolean.FALSE, p.get("available_now"));
    assertEquals(Boolean.FALSE, p.get("verified"));
    assertEquals("Deleted partner", p.get("business_name"));
    assertNull(p.get("description"));
    assertEquals("", p.get("address"));
    assertEquals(0, count("SELECT COUNT(*) FROM provider_live_location WHERE provider_id=?", partner));
  }

  @Test void openBookingBlocksDeletionOnEitherSide() {
    long partnerUser = user("CUSTOMER");
    long partner = provider(partnerUser);
    long customer = user("CUSTOMER");
    booking(customer, partner, "ON_THE_WAY");

    var service = new AccountDeletionService(db);
    assertThrows(IllegalArgumentException.class, () -> service.delete(customer));
    assertThrows(IllegalArgumentException.class, () -> service.delete(partnerUser));
    assertEquals(Boolean.TRUE, db.queryForObject("SELECT enabled FROM users WHERE id=?", Boolean.class, customer));
  }

  @Test void staffAndAlreadyDeletedAccountsAreRefused() {
    long admin = user("ADMIN");
    var service = new AccountDeletionService(db);
    assertThrows(ForbiddenException.class, () -> service.delete(admin));
    long customer = user("CUSTOMER");
    service.delete(customer);
    assertThrows(ForbiddenException.class, () -> service.delete(customer));
  }
}
