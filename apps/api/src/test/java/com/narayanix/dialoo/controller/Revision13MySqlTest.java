package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.PermissionService;
import com.narayanix.dialoo.service.Sql;
import jakarta.servlet.http.HttpServletRequest;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.Base64;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.server.ResponseStatusException;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

@EnabledIfEnvironmentVariable(named = "DIALOO_TEST_MYSQL_URL", matches = "jdbc:mysql://127\\.0\\.0\\.1:33306/dialoo_r13_[a-z0-9_]+")
class Revision13MySqlTest {
  private static JdbcTemplate database;
  private static TransactionTemplate transaction;
  private final CurrentUser users = mock(CurrentUser.class);

  @BeforeAll
  static void migrateDisposableSchema() {
    var source = new DriverManagerDataSource(System.getenv("DIALOO_TEST_MYSQL_URL"),
        System.getenv("DIALOO_TEST_MYSQL_USER"), System.getenv("DIALOO_TEST_MYSQL_PASSWORD"));
    Flyway.configure().dataSource(source).locations("classpath:db/migration").load().migrate();
    database = new JdbcTemplate(source);
    transaction = new TransactionTemplate(new DataSourceTransactionManager(source));
  }

  private Authentication actor(long id, String type) {
    var authentication = mock(Authentication.class);
    when(users.id(authentication)).thenReturn(id);
    when(users.actor(authentication)).thenReturn(type);
    return authentication;
  }

  private long fixtureUser() {
    return new Sql(database).insert("INSERT INTO users(full_name,phone,password_hash) VALUES(?,?,?)",
        "Disposable test user", UUID.randomUUID().toString().substring(0, 18), "test-fixture");
  }

  @Test
  void delayedAccountAndRoleWritesCannotReplaceNewerAssociation() {
    long owner = fixtureUser();
    long other = fixtureUser();
    var customer = actor(owner, "CUSTOMER");
    var partner = actor(other, "PROVIDER");
    var changedRole = actor(other, "CUSTOMER");
    var devices = new DeviceController(database, users);
    var key = installation();
    String oldToken = UUID.randomUUID().toString();
    String rotated = UUID.randomUUID().toString();
    apply(devices, key, 1, oldToken, customer);
    apply(devices, key, 3, rotated, partner);
    assertThrows(ResponseStatusException.class, () -> apply(devices, key, 2, oldToken, customer));
    apply(devices, key, 3, rotated, partner);
    apply(devices, key, 5, rotated, changedRole);
    assertThrows(ResponseStatusException.class, () -> apply(devices, key, 4, null, partner));
    assertEquals(other, database.queryForObject("SELECT user_id FROM device_tokens WHERE token=?", Long.class, rotated));
    assertEquals("CUSTOMER", database.queryForObject("SELECT actor FROM device_tokens WHERE token=?", String.class, rotated));
    assertEquals(1, database.queryForObject("SELECT COUNT(*) FROM device_tokens WHERE token=? AND disabled_at IS NOT NULL", Integer.class, oldToken));
  }

  @Test
  void concurrentRegisterAndRemoveFinishAtTheNewerRevision() throws Exception {
    var customer = actor(fixtureUser(), "CUSTOMER");
    var devices = new DeviceController(database, users);
    var key = installation();
    String token = UUID.randomUUID().toString();
    apply(devices, key, 1, token, customer);
    var ready = new CountDownLatch(2);
    try (var workers = Executors.newFixedThreadPool(2)) {
      var older = workers.submit(() -> {
        awaitRace(ready);
        try { apply(devices, key, 2, token, customer); }
        catch (ResponseStatusException ex) { assertEquals(409, ex.getStatusCode().value()); }
      });
      var newer = workers.submit(() -> {
        awaitRace(ready);
        apply(devices, key, 3, null, customer);
      });
      older.get(15, TimeUnit.SECONDS);
      newer.get(15, TimeUnit.SECONDS);
    }
    assertEquals(1, database.queryForObject("SELECT COUNT(*) FROM device_tokens WHERE token=? AND disabled_at IS NOT NULL", Integer.class, token));
  }

  @Test
  void overlappingRevenueScheduleIsRejectedAndFreeRemainsActive() {
    var controller = new RevenueConfigurationController(database, new Sql(database),
        mock(PermissionService.class), users, mock(AuditService.class));
    var staff = actor(fixtureUser(), "ADMIN");
    var request = mock(HttpServletRequest.class);
    // Roll back the fixture schedule so repeated runs on the same disposable DB remain independent.
    transaction.executeWithoutResult(status -> {
      var start = LocalDateTime.now(java.time.Clock.systemUTC()).plusDays(60);
      var first = proposal(start);
      assertEquals("FREE", controller.save(first, staff, request).get("activeMode"));
      assertThrows(ResponseStatusException.class, () -> controller.save(proposal(start.plusDays(29)), staff, request));
      assertThrows(IllegalArgumentException.class, () -> controller.save(proposal(start.minusDays(90)), staff, request));
      assertEquals("FREE", controller.view(staff).get("activeMode"));
      assertEquals(false, controller.view(staff).get("gatewayReady"));
      status.setRollbackOnly();
    });
  }

  @Test
  void repeatedBookingSubmissionRunsCreationAndAttachmentHandlingOnce() throws Exception {
    long owner = fixtureUser();
    long partnerUser = fixtureUser();
    var customer = actor(owner, "CUSTOMER");
    var insert = new Sql(database);
    String categoryName = UUID.randomUUID().toString();
    long category = insert.insert("INSERT INTO categories(name,slug) VALUES(?,?)", categoryName, categoryName);
    // public_id is NOT NULL and unique since V4.
    long provider = insert.insert("INSERT INTO providers(user_id,business_name,category_id,address,city,public_id) VALUES(?,?,?,?,?,?)",
        partnerUser, "Fixture services", category, "Fixture address", "Fixture city",
        "DL-T" + UUID.randomUUID().toString().replace("-", "").substring(0, 12).toUpperCase());
    var bookings = mock(com.narayanix.dialoo.service.BookingService.class);
    var photos = mock(com.narayanix.dialoo.media.BookingPhotoService.class);
    var controller = new BookingController(database, users, bookings, null, insert, photos, null, null);
    var request = new BookingController.BookingCreate(provider, /* serviceId */ null, "Test address",
        /* description, scheduledAt, urgency, couponCode, contactName, contactPhone */ null, null, null, null, null, null,
        /* latitude, longitude */ null, null,
        /* label, landmark, locality, city, district, state, pincode, partnerInstructions */ null, null, null, null, null, null, null, null,
        /* forSomeoneElse */ false, /* sourceAddressId */ null, /* photoDraftIds */ null, /* quoteToken */ null,
        /* requestedMinutes */ null, /* requestedQuantity */ null);
    when(bookings.create(eq(owner), any(), isNull(), isNull())).thenAnswer(call -> java.util.Map.of(
        "id", insert.insert("INSERT INTO bookings(customer_id,provider_id,category_id,service_address,booking_code) VALUES(?,?,?,?,?)",
            owner, provider, category, "Test address", UUID.randomUUID().toString().substring(0, 20))));
    when(bookings.detailFor(anyLong())).thenAnswer(call -> java.util.Map.of("id", call.getArgument(0)));
    var ready = new CountDownLatch(2);
    var key = UUID.randomUUID().toString();
    java.util.concurrent.Callable<Object> submit = () -> {
      awaitRace(ready);
      return transaction.execute(status -> controller.create(request, key, customer).get("id"));
    };
    try (var workers = Executors.newFixedThreadPool(2)) {
      var first = workers.submit(submit);
      var second = workers.submit(submit);
      assertEquals(first.get(15, TimeUnit.SECONDS), second.get(15, TimeUnit.SECONDS));
    }
    verify(bookings).create(eq(owner), any(), isNull(), isNull());
    verify(photos).attachDrafts(eq(owner), anyLong(), eq(java.util.List.of()));
    assertEquals(1, database.queryForObject("SELECT COUNT(*) FROM bookings WHERE customer_id=?", Integer.class, owner));
  }

  @Test
  void concurrentOtpVerificationConsumesTheCodeOnce() throws Exception {
    var otp = new com.narayanix.dialoo.service.OtpService(database,
        mock(com.narayanix.dialoo.service.SmsSender.class), "disposable-test-secret",
        300, 30, 5, 5, 20, true);
    String phone = "9" + String.format(java.util.Locale.ROOT, "%09d",
        new java.security.SecureRandom().nextInt(1_000_000_000));
    String code = otp.request(phone, null).devOtp();
    var ready = new CountDownLatch(2);
    java.util.concurrent.Callable<Boolean> submit = () -> {
      awaitRace(ready);
      try { return phone.equals(otp.verify(phone, code)); }
      catch (IllegalArgumentException alreadyUsed) { return false; }
    };
    try (var workers = Executors.newFixedThreadPool(2)) {
      var first = workers.submit(submit);
      var second = workers.submit(submit);
      assertNotEquals(first.get(15, TimeUnit.SECONDS), second.get(15, TimeUnit.SECONDS));
    }
  }

  private static String installation() {
    var bytes = new byte[32];
    new java.security.SecureRandom().nextBytes(bytes);
    return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
  }

  private static void apply(DeviceController devices, String key, long revision, String token, Authentication actor) {
    transaction.executeWithoutResult(status -> devices.updateInstallation(
        new DeviceController.InstallationOperation(key, revision, token, token == null ? null : "ANDROID", "en"), actor));
  }

  private static void awaitRace(CountDownLatch ready) {
    ready.countDown();
    try {
      assertTrue(ready.await(10, TimeUnit.SECONDS));
    } catch (InterruptedException ex) {
      Thread.currentThread().interrupt();
      throw new AssertionError(ex);
    }
  }

  private static RevenueConfigurationController.Proposal proposal(LocalDateTime start) {
    return new RevenueConfigurationController.Proposal("HYBRID", "MONTHLY", 30, 3, false,
        7, BigDecimal.ONE, BigDecimal.ZERO, start);
  }
}
