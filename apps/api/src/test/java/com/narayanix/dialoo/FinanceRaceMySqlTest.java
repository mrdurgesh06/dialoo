package com.narayanix.dialoo;

import com.narayanix.dialoo.controller.AdditionalWorkController;
import com.narayanix.dialoo.controller.InspectionQuotationController;
import com.narayanix.dialoo.media.FeatureMedia;
import com.narayanix.dialoo.service.BookingService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.NotificationService;
import com.narayanix.dialoo.service.Sql;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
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

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

/**
 * Whole-stack financial race fixtures: the real BookingService, AdditionalWorkController and
 * InspectionQuotationController run their real SQL against a disposable MySQL server, each racer in
 * its own transaction and connection. Only notification and media side effects are stubbed.
 * Assertions read the committed rows afterwards.
 */
@EnabledIfEnvironmentVariable(named = "DIALOO_TEST_MYSQL_URL", matches = "jdbc:mysql://127\\.0\\.0\\.1:33306/dialoo_r13_[a-z0-9_]+")
class FinanceRaceMySqlTest {
  private static final BigDecimal BASE = new BigDecimal("500.00");
  private static JdbcTemplate db;
  private static TransactionTemplate tx;

  private final CurrentUser users = mock(CurrentUser.class);
  private final NotificationService notify = mock(NotificationService.class);
  private final FeatureMedia media = mock(FeatureMedia.class);
  private BookingService bookings;
  private AdditionalWorkController work;
  private InspectionQuotationController quotes;

  @BeforeAll
  static void migrate() {
    var source = new DriverManagerDataSource(System.getenv("DIALOO_TEST_MYSQL_URL"),
        System.getenv("DIALOO_TEST_MYSQL_USER"), System.getenv("DIALOO_TEST_MYSQL_PASSWORD"));
    Flyway.configure().dataSource(source).locations("classpath:db/migration").load().migrate();
    db = new JdbcTemplate(source);
    tx = new TransactionTemplate(new DataSourceTransactionManager(source));
  }

  private record Fixture(long booking, long customer, long partner, Authentication customerAuth, Authentication partnerAuth) {}

  private void services() {
    var sql = new Sql(db);
    bookings = new BookingService(db, sql, notify, null, null, null,
        mock(com.narayanix.dialoo.tracking.TrackingSessionService.class), null, null);
    work = new AdditionalWorkController(db, sql, users, notify, media);
    quotes = new InspectionQuotationController(db, users, sql, notify, media);
  }

  private Fixture booking(String status, String pricingType) {
    services();
    var sql = new Sql(db);
    long customer = user("Race customer");
    long partner = user("Race partner");
    String slug = "race-" + UUID.randomUUID();
    long category = sql.insert("INSERT INTO categories(name,slug) VALUES(?,?)", slug, slug);
    long provider = sql.insert("INSERT INTO providers(user_id,business_name,category_id,address,city,public_id) VALUES(?,?,?,?,?,?)",
        partner, "Race services", category, "Fixture address", "Fixture city", "DL-R" + hex(12));
    long booking = sql.insert("""
        INSERT INTO bookings(customer_id,provider_id,category_id,service_address,booking_code,status,start_code,
          service_amount,total_amount) VALUES(?,?,?,?,?,?,?,?,?)""",
        customer, provider, category, "Race address", "RACE-" + hex(12), status, "4321", BASE, BASE);
    db.update("""
        INSERT INTO booking_price_snapshots(booking_id,provider_id,service_name,labour_amount,travel_amount,tax_amount,
          discount_amount,original_total,pricing_type,inspection_fee_policy) VALUES(?,?,?,?,0,0,0,?,?,?)""",
        booking, provider, "Race service", BASE, BASE, pricingType,
        "INSPECTION_QUOTE".equals(pricingType) ? "SEPARATE" : null);
    return new Fixture(booking, customer, partner, actor(customer, "CUSTOMER"), actor(partner, "PROVIDER"));
  }

  private long user(String name) {
    return new Sql(db).insert("INSERT INTO users(full_name,phone,password_hash) VALUES(?,?,?)", name, "8" + digits(9), "fixture");
  }

  private Authentication actor(long id, String type) {
    var auth = mock(Authentication.class);
    when(users.id(auth)).thenReturn(id);
    when(users.actor(auth)).thenReturn(type);
    return auth;
  }

  private long requestWork(Fixture f, String amount) {
    var item = new AdditionalWorkController.Item("LABOUR", "Extra fitting", BigDecimal.ONE, new BigDecimal(amount));
    var request = new AdditionalWorkController.Request(UUID.randomUUID(), "Extra fitting", "Found during work",
        List.of(item), null, null, null, null, null, null);
    return ((Number) tx.execute(s -> work.submit(f.booking(), request, f.partnerAuth())).get("id")).longValue();
  }

  /** Runs every racer at the same instant, each in its own transaction; returns each outcome or failure. */
  @SafeVarargs
  private static List<Object> race(Callable<Object>... racers) throws Exception {
    var pool = Executors.newFixedThreadPool(racers.length);
    var ready = new CountDownLatch(racers.length);
    try {
      List<Future<Object>> futures = new ArrayList<>();
      for (var racer : racers) {
        futures.add(pool.submit(() -> {
          ready.countDown();
          assertTrue(ready.await(10, TimeUnit.SECONDS));
          return tx.execute(s -> {
            try { return racer.call(); }
            catch (RuntimeException e) { throw e; }
            catch (Exception e) { throw new IllegalStateException(e); }
          });
        }));
      }
      List<Object> outcomes = new ArrayList<>();
      for (var future : futures) {
        try { outcomes.add(future.get(60, TimeUnit.SECONDS)); }
        catch (ExecutionException e) { outcomes.add(e.getCause()); }
      }
      return outcomes;
    } finally {
      pool.shutdownNow();
    }
  }

  private static long failures(List<Object> outcomes) {
    return outcomes.stream().filter(Throwable.class::isInstance).count();
  }

  private BigDecimal total(long booking) {
    return db.queryForObject("SELECT total_amount FROM bookings WHERE id=?", BigDecimal.class, booking);
  }

  @Test
  void approvalRacingRejectionLeavesOneDecisionAndAConsistentTotal() throws Exception {
    var f = booking("IN_PROGRESS", "FIXED_PRICE");
    long id = requestWork(f, "200.00");
    var outcomes = race(
        () -> work.decide(f.booking(), id, new AdditionalWorkController.Decision(true), f.customerAuth()),
        () -> work.decide(f.booking(), id, new AdditionalWorkController.Decision(false), f.customerAuth()));
    assertEquals(1, failures(outcomes), outcomes.toString());
    String status = db.queryForObject("SELECT status FROM booking_additional_work WHERE id=?", String.class, id);
    assertEquals("APPROVED".equals(status) ? new BigDecimal("700.00") : BASE, total(f.booking()));
  }

  @Test
  void duplicateApprovalAddsTheChargeOnce() throws Exception {
    var f = booking("IN_PROGRESS", "FIXED_PRICE");
    long id = requestWork(f, "200.00");
    var approve = (Callable<Object>) () -> work.decide(f.booking(), id, new AdditionalWorkController.Decision(true), f.customerAuth());
    var outcomes = race(approve, approve, approve);
    assertEquals(0, failures(outcomes), outcomes.toString());
    assertEquals(new BigDecimal("700.00"), total(f.booking()));
  }

  @Test
  void concurrentApprovalsOfDifferentRequestsLoseNoUpdate() throws Exception {
    var f = booking("IN_PROGRESS", "FIXED_PRICE");
    long first = requestWork(f, "200.00");
    long second = requestWork(f, "300.00");
    var outcomes = race(
        () -> work.decide(f.booking(), first, new AdditionalWorkController.Decision(true), f.customerAuth()),
        () -> work.decide(f.booking(), second, new AdditionalWorkController.Decision(true), f.customerAuth()));
    assertEquals(0, failures(outcomes), outcomes.toString());
    assertEquals(new BigDecimal("1000.00"), total(f.booking()));
  }

  @Test
  void duplicateWorkSubmissionWithOneKeyCreatesOneRequest() throws Exception {
    var f = booking("IN_PROGRESS", "FIXED_PRICE");
    var item = new AdditionalWorkController.Item("LABOUR", "Retry", BigDecimal.ONE, new BigDecimal("150.00"));
    var request = new AdditionalWorkController.Request(UUID.randomUUID(), "Retry", "Network retry", List.of(item),
        null, null, null, null, null, null);
    Callable<Object> submit = () -> work.submit(f.booking(), request, f.partnerAuth());
    race(submit, submit, submit);
    assertEquals(1, db.queryForObject("SELECT COUNT(*) FROM booking_additional_work WHERE booking_id=?", Integer.class, f.booking()));
  }

  @Test
  void approvalRacingCompletionProducesOneInvoiceMatchingTheBooking() throws Exception {
    var f = booking("IN_PROGRESS", "FIXED_PRICE");
    long id = requestWork(f, "200.00");
    var outcomes = race(
        () -> work.decide(f.booking(), id, new AdditionalWorkController.Decision(true), f.customerAuth()),
        () -> bookings.transition(f.booking(), f.partner(), "PROVIDER", "COMPLETED", null, null, null));
    String status = db.queryForObject("SELECT status FROM booking_additional_work WHERE id=?", String.class, id);
    Map<String, Object> b = db.queryForMap("SELECT status,total_amount,final_amount FROM bookings WHERE id=?", f.booking());
    assertEquals("COMPLETED", b.get("status"), outcomes.toString());
    // Either the approval committed first (and is billed) or completion expired the pending request.
    if ("APPROVED".equals(status)) {
      assertEquals(0, failures(outcomes));
      assertEquals(new BigDecimal("700.00"), b.get("total_amount"));
    } else {
      assertEquals("EXPIRED", status);
      assertEquals(1, failures(outcomes));
      assertEquals(BASE, b.get("total_amount"));
    }
    assertEquals(b.get("total_amount"), b.get("final_amount"));
    var invoices = db.queryForList("SELECT total_amount,labour_amount FROM invoices WHERE booking_id=?", f.booking());
    assertEquals(1, invoices.size());
    assertEquals(b.get("total_amount"), invoices.getFirst().get("total_amount"));
    assertEquals(b.get("total_amount"), invoices.getFirst().get("labour_amount"));
  }

  @Test
  void concurrentCompletionCompletesOnceWithOneInvoice() throws Exception {
    var f = booking("IN_PROGRESS", "FIXED_PRICE");
    long provider = db.queryForObject("SELECT provider_id FROM bookings WHERE id=?", Long.class, f.booking());
    int before = db.queryForObject("SELECT completed_jobs_count FROM providers WHERE id=?", Integer.class, provider);
    Callable<Object> complete = () -> bookings.transition(f.booking(), f.partner(), "PROVIDER", "COMPLETED", null, null, null);
    var outcomes = race(complete, complete, complete);
    assertEquals(2, failures(outcomes), outcomes.toString());
    assertEquals(1, db.queryForObject("SELECT COUNT(*) FROM invoices WHERE booking_id=?", Integer.class, f.booking()));
    assertEquals(before + 1, db.queryForObject("SELECT completed_jobs_count FROM providers WHERE id=?", Integer.class, provider));
    assertEquals(1, db.queryForObject("SELECT COUNT(*) FROM booking_status_history WHERE booking_id=? AND to_status='COMPLETED'", Integer.class, f.booking()));
  }

  @Test
  void quotationApprovalRacingRejectionAppliesAtMostOnePrice() throws Exception {
    var f = booking("ON_THE_WAY", "INSPECTION_QUOTE");
    long provider = db.queryForObject("SELECT provider_id FROM bookings WHERE id=?", Long.class, f.booking());
    db.update("INSERT INTO tracking_sessions(booking_id,provider_id,status,started_at,arrived_at) VALUES(?,?,'ARRIVED',UTC_TIMESTAMP(),UTC_TIMESTAMP())",
        f.booking(), provider);
    long quote = new Sql(db).insert("""
        INSERT INTO inspection_quotations(booking_id,requested_by,revision,status,description,labour,materials,discount,fee_credit,payable,
          validity_hours,submitted_at,expires_at) VALUES(?,?,1,'SUBMITTED','Replace part',800,200,0,0,1000,24,UTC_TIMESTAMP(),DATE_ADD(UTC_TIMESTAMP(),INTERVAL 1 DAY))""",
        f.booking(), f.partner());
    var outcomes = race(
        () -> quotes.action(f.booking(), quote, new InspectionQuotationController.Action("APPROVE"), f.customerAuth()),
        () -> quotes.action(f.booking(), quote, new InspectionQuotationController.Action("REJECT"), f.customerAuth()),
        () -> quotes.action(f.booking(), quote, new InspectionQuotationController.Action("APPROVE"), f.customerAuth()));
    String status = db.queryForObject("SELECT status FROM inspection_quotations WHERE id=?", String.class, quote);
    assertTrue(Set.of("APPROVED", "REJECTED").contains(status));
    assertEquals("APPROVED".equals(status) ? new BigDecimal("1000.00") : BASE, total(f.booking()), outcomes.toString());
    long version = db.queryForObject("SELECT version FROM bookings WHERE id=?", Long.class, f.booking());
    assertEquals("APPROVED".equals(status) ? 1 : 0, version, "booking price may change at most once");
  }


  private static String hex(int length) { return UUID.randomUUID().toString().replace("-", "").substring(0, length); }

  private static String digits(int length) {
    return String.valueOf(Math.abs(UUID.randomUUID().getLeastSignificantBits())).substring(0, length);
  }
}
