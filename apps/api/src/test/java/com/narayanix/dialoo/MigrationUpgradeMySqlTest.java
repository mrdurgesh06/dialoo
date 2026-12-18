package com.narayanix.dialoo;

import com.narayanix.dialoo.service.Sql;
import java.util.Map;
import java.util.UUID;
import java.util.function.Consumer;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.MigrationState;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Migration rehearsal against a disposable MySQL server only (same gate as Revision13MySqlTest).
 * Each case creates its own throwaway schema next to the configured one, never runs Flyway clean,
 * repair or baseline, and drops only the schema it created.
 */
@EnabledIfEnvironmentVariable(named = "DIALOO_TEST_MYSQL_URL", matches = "jdbc:mysql://127\\.0\\.0\\.1:33306/dialoo_r13_[a-z0-9_]+")
class MigrationUpgradeMySqlTest {
  private static final String LOCATION = "classpath:db/migration";

  @Test
  void freshInstallAppliesEveryMigrationAndValidates() {
    withDisposableSchema("fresh", source -> {
      var flyway = flyway(source, null);
      flyway.migrate();
      flyway.validate();
      var info = flyway.info();
      assertEquals(0, info.pending().length);
      for (var applied : info.applied()) assertEquals(MigrationState.SUCCESS, applied.getState(), applied.getScript());
      assertEquals("55", info.current().getVersion().getVersion());
      var db = new JdbcTemplate(source);
      assertEquals(1, db.queryForObject("SELECT COUNT(*) FROM revenue_schedule_lock", Integer.class));
      // V54: every seeded catalogue row carries a Devanagari display name; English stays the source of truth.
      assertEquals(0, db.queryForObject("SELECT COUNT(*) FROM categories WHERE name_hi IS NULL OR description_hi IS NULL OR name_hi NOT REGEXP '[ऀ-ॿ]'", Integer.class));
      assertEquals(0, db.queryForObject("SELECT COUNT(*) FROM services WHERE name_hi IS NULL OR name_hi NOT REGEXP '[ऀ-ॿ]'", Integer.class));
      assertEquals(0, db.queryForObject("SELECT COUNT(*) FROM subscription_plans WHERE name_hi IS NULL OR features_hi IS NULL", Integer.class));
      assertEquals("इलेक्ट्रीशियन", db.queryForObject("SELECT name_hi FROM categories WHERE slug='electrician'", String.class));
      assertEquals("Electrician", db.queryForObject("SELECT name FROM categories WHERE slug='electrician'", String.class));
      partnerRateUpsertRunsOnMySql(source);
      renamedCatalogueRowsDropStaleHindi(db);
    });
  }

  /** Admin rename rule: an omitted Hindi name survives an unchanged English name but never a renamed one. */
  private static void renamedCatalogueRowsDropStaleHindi(JdbcTemplate db) {
    String update = "UPDATE services SET " + com.narayanix.dialoo.controller.AdminController.hindiFollowing("name_hi", "name") + ",name=? WHERE id=?";
    long id = db.queryForObject("SELECT id FROM services WHERE name_hi IS NOT NULL ORDER BY id LIMIT 1", Long.class);
    String english = db.queryForObject("SELECT name FROM services WHERE id=?", String.class, id);
    String hindi = db.queryForObject("SELECT name_hi FROM services WHERE id=?", String.class, id);
    db.update(update, null, null, english, english, english, id);
    assertEquals(hindi, db.queryForObject("SELECT name_hi FROM services WHERE id=?", String.class, id), "same English keeps Hindi");
    db.update(update, null, null, english + " Pro", english + " Pro", english + " Pro", id);
    assertNull(db.queryForObject("SELECT name_hi FROM services WHERE id=?", String.class, id), "renamed English drops the old Hindi");
    db.update(update, " नया नाम ", " नया नाम ", english, english, english, id);
    assertEquals("नया नाम", db.queryForObject("SELECT name_hi FROM services WHERE id=?", String.class, id), "rename with new Hindi stores it trimmed");
    db.update(update, "", "", english, english, english, id);
    assertNull(db.queryForObject("SELECT name_hi FROM services WHERE id=?", String.class, id), "blank clears");
    assertEquals(english, db.queryForObject("SELECT name FROM services WHERE id=?", String.class, id));
  }

  /** Regression: the Partner rate upsert failed on MySQL 8.0 with "Column 'price' in field list is ambiguous". */
  private static void partnerRateUpsertRunsOnMySql(DriverManagerDataSource source) {
    var connection = new org.springframework.jdbc.datasource.SingleConnectionDataSource(source.getUrl(), source.getUsername(), source.getPassword(), true);
    try {
      var db = new JdbcTemplate(connection);
      db.execute("SET FOREIGN_KEY_CHECKS=0"); // SQL semantics only: no provider row is needed for this statement.
      String sql = com.narayanix.dialoo.controller.ServicePricingController.upsertOfferSql();
      Long service = db.queryForObject("SELECT MIN(id) FROM services", Long.class);
      db.update(sql, 990001L, service, new java.math.BigDecimal("149.00"), true);
      Integer first = db.queryForObject("SELECT pricing_version FROM provider_services WHERE provider_id=990001", Integer.class);
      db.update(sql, 990001L, service, new java.math.BigDecimal("149.00"), true);
      assertEquals(first, db.queryForObject("SELECT pricing_version FROM provider_services WHERE provider_id=990001", Integer.class));
      db.update(sql, 990001L, service, new java.math.BigDecimal("175.00"), true);
      assertEquals(first + 1, db.queryForObject("SELECT pricing_version FROM provider_services WHERE provider_id=990001", Integer.class));
      db.update(sql, 990001L, service, new java.math.BigDecimal("175.00"), false);
      assertEquals(first + 2, db.queryForObject("SELECT pricing_version FROM provider_services WHERE provider_id=990001", Integer.class));
      assertEquals(0, new java.math.BigDecimal("175.00").compareTo(db.queryForObject("SELECT price FROM provider_services WHERE provider_id=990001", java.math.BigDecimal.class)));
      db.execute("SET FOREIGN_KEY_CHECKS=1");
    } finally {
      connection.destroy();
    }
  }

  @Test
  void upgradeToV54AddsHindiOnlyToUnchangedSeedRowsAndKeepsPlansAndPrices() {
    withDisposableSchema("v54", source -> {
      flyway(source, "53").migrate();
      var db = new JdbcTemplate(source);
      // An Admin renamed one seeded category and one seeded service before the upgrade: they must not get a mismatched Hindi label.
      db.update("UPDATE categories SET name='Electrical Works' WHERE slug='electrician'");
      db.update("UPDATE services s JOIN categories c ON c.id=s.category_id SET s.name='Ceiling fan fitting' WHERE c.slug='electrician' AND s.slug='fan-repair'");
      var plansBefore = db.queryForList("SELECT id,name,price,billing_period,features,request_limit,active FROM subscription_plans ORDER BY id");
      var pricesBefore = db.queryForList("SELECT id,name,base_price,is_active FROM services ORDER BY id");

      var latest = flyway(source, null);
      latest.migrate();
      latest.validate();
      assertEquals("55", latest.info().current().getVersion().getVersion());

      assertNull(db.queryForObject("SELECT name_hi FROM categories WHERE slug='electrician'", String.class));
      assertEquals("वायरिंग, पंखे, स्विच, इन्वर्टर", db.queryForObject("SELECT description_hi FROM categories WHERE slug='electrician'", String.class));
      assertNull(db.queryForObject("SELECT s.name_hi FROM services s JOIN categories c ON c.id=s.category_id WHERE c.slug='electrician' AND s.slug='fan-repair'", String.class));
      assertEquals("प्लंबर", db.queryForObject("SELECT name_hi FROM categories WHERE slug='plumber'", String.class));
      assertEquals("स्विचबोर्ड और सॉकेट मरम्मत", db.queryForObject("SELECT s.name_hi FROM services s JOIN categories c ON c.id=s.category_id WHERE c.slug='electrician' AND s.slug='switchboard'", String.class));
      assertEquals(plansBefore, db.queryForList("SELECT id,name,price,billing_period,features,request_limit,active FROM subscription_plans ORDER BY id"));
      assertEquals(pricesBefore, db.queryForList("SELECT id,name,base_price,is_active FROM services ORDER BY id"));
      assertEquals("निःशुल्क", db.queryForObject("SELECT name_hi FROM subscription_plans WHERE name='Free'", String.class));
      // The repeatable search view exposes the Hindi category name for clients and search.
      assertEquals(1, db.queryForList("SHOW COLUMNS FROM v_provider_search LIKE 'category_hi'").size());
    });
  }

  @Test
  void upgradeFromV52PreservesBookingsInvoicesDevicesAndNotifications() {
    withDisposableSchema("upgrade", source -> {
      flyway(source, "52").migrate();
      var db = new JdbcTemplate(source);
      assertEquals("52", flyway(source, "52").info().current().getVersion().getVersion());

      var sql = new Sql(db);
      long customer = sql.insert("INSERT INTO users(full_name,phone,password_hash) VALUES(?,?,?)", "Upgrade customer", phone(), "fixture");
      long partnerUser = sql.insert("INSERT INTO users(full_name,phone,password_hash) VALUES(?,?,?)", "Upgrade partner", phone(), "fixture");
      String slug = "upgrade-" + UUID.randomUUID();
      long category = sql.insert("INSERT INTO categories(name,slug) VALUES(?,?)", slug, slug);
      long provider = sql.insert("INSERT INTO providers(user_id,business_name,category_id,address,city,public_id) VALUES(?,?,?,?,?,?)",
          partnerUser, "Upgrade services", category, "Fixture address", "Fixture city", "DL-U" + hex(10));
      long booking = sql.insert("INSERT INTO bookings(customer_id,provider_id,category_id,service_address,booking_code) VALUES(?,?,?,?,?)",
          customer, provider, category, "Upgrade address", "UPG-" + hex(12));
      sql.insert("INSERT INTO invoices(booking_id,invoice_number,labour_amount,material_amount,travel_amount,tax_amount,discount_amount,total_amount,payment_status) VALUES(?,?,?,?,?,?,?,?,?)",
          booking, "INV-" + hex(10), 450.00, 120.50, 30.00, 54.09, 25.00, 629.59, "PAID");
      String token = "fcm-" + UUID.randomUUID();
      sql.insert("INSERT INTO device_tokens(user_id,token,platform) VALUES(?,?,?)", customer, token, "ANDROID");
      sql.insert("INSERT INTO notifications(user_id,type,title,body) VALUES(?,?,?,?)", customer, "BOOKING", "बुकिंग स्वीकार की गई", "Hindi text must survive");

      Map<String, Object> bookingBefore = db.queryForMap("SELECT * FROM bookings WHERE id=?", booking);
      Map<String, Object> invoiceBefore = db.queryForMap("SELECT * FROM invoices WHERE booking_id=?", booking);
      Map<String, Object> deviceBefore = db.queryForMap("SELECT * FROM device_tokens WHERE token=?", token);
      Map<String, Object> notificationBefore = db.queryForMap("SELECT * FROM notifications WHERE user_id=?", customer);

      var latest = flyway(source, null);
      latest.migrate();
      latest.validate();
      assertEquals("55", latest.info().current().getVersion().getVersion());

      Map<String, Object> bookingAfter = db.queryForMap("SELECT * FROM bookings WHERE id=?", booking);
      bookingBefore.forEach((column, value) -> assertEquals(value, bookingAfter.get(column), "bookings." + column));
      assertNull(bookingAfter.get("submission_key"));
      assertNull(bookingAfter.get("submission_payload"));
      assertEquals(invoiceBefore, db.queryForMap("SELECT * FROM invoices WHERE booking_id=?", booking));
      Map<String, Object> deviceAfter = db.queryForMap("SELECT * FROM device_tokens WHERE token=?", token);
      deviceBefore.forEach((column, value) -> assertEquals(value, deviceAfter.get(column), "device_tokens." + column));
      assertNull(deviceAfter.get("installation_hash"));
      assertEquals(notificationBefore, db.queryForMap("SELECT * FROM notifications WHERE user_id=?", customer));

      // Legacy clients send no submission key: several keyless bookings for one customer must remain possible.
      sql.insert("INSERT INTO bookings(customer_id,provider_id,category_id,service_address,booking_code) VALUES(?,?,?,?,?)",
          customer, provider, category, "Upgrade address", "UPG-" + hex(12));
      assertEquals(2, db.queryForObject("SELECT COUNT(*) FROM bookings WHERE customer_id=? AND submission_key IS NULL", Integer.class, customer));
      assertEquals(0, db.queryForObject("SELECT COUNT(*) FROM push_installations", Integer.class));
    });
  }

  /**
   * A target-limited run stands in for an older release: Flyway still applies repeatable migrations at any target,
   * and the current R__reporting_views.sql reads columns added by later versions (V54 name_hi), so the older stage
   * skips repeatables. The final run applies them after every versioned migration, exactly as a real upgrade does.
   */
  private static Flyway flyway(DriverManagerDataSource source, String target) {
    var config = Flyway.configure().dataSource(source).locations(LOCATION);
    if (target != null) config.target(target).repeatableSqlMigrationPrefix("SKIPPED_IN_OLDER_RELEASE_STAGE");
    return config.load();
  }

  private static void withDisposableSchema(String purpose, Consumer<DriverManagerDataSource> body) {
    String base = System.getenv("DIALOO_TEST_MYSQL_URL");
    String user = System.getenv("DIALOO_TEST_MYSQL_USER");
    String password = System.getenv("DIALOO_TEST_MYSQL_PASSWORD");
    String schema = "dialoo_r13_" + purpose + "_" + hex(8);
    var admin = new JdbcTemplate(new DriverManagerDataSource(base, user, password));
    admin.execute("CREATE DATABASE " + schema + " CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci");
    try {
      body.accept(new DriverManagerDataSource(base.replaceFirst("/dialoo_r13_[a-z0-9_]+", "/" + schema), user, password));
    } finally {
      admin.execute("DROP DATABASE " + schema);
    }
  }

  private static String hex(int length) {
    return UUID.randomUUID().toString().replace("-", "").substring(0, length);
  }

  private static String phone() {
    return "9" + String.valueOf(Math.abs(UUID.randomUUID().getMostSignificantBits())).substring(0, 9);
  }
}
