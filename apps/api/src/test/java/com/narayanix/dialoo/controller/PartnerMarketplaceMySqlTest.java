package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.NotificationService;
import com.narayanix.dialoo.service.PermissionService;
import com.narayanix.dialoo.service.PricingService;
import com.narayanix.dialoo.service.Sql;
import java.math.BigDecimal;
import java.security.SecureRandom;
import java.util.HexFormat;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.function.Consumer;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.authority.SimpleGrantedAuthority;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

/** Multi-category partners and partner-controlled offers against real MySQL and the real migrations (V57). */
@EnabledIfEnvironmentVariable(named = "DIALOO_TEST_MYSQL_URL", matches = "jdbc:mysql://127\\.0\\.0\\.1:33306/dialoo_r13_[a-z0-9_]+")
class PartnerMarketplaceMySqlTest {
  private static final SecureRandom RANDOM = new SecureRandom();
  private static JdbcTemplate db;
  private static Sql sql;
  private static final CurrentUser me = mock(CurrentUser.class);
  private static ProviderController providers;
  private static ServicePricingController offers;
  private static PartnerCategoryController categories;
  private static PricingService pricing;
  private static PartnerOnboardingController onboarding;
  private static AdminPartnerOfferingsController admin;
  private static final com.fasterxml.jackson.databind.ObjectMapper JSON = new com.fasterxml.jackson.databind.ObjectMapper();

  @BeforeAll
  static void wire() {
    var source = new DriverManagerDataSource(System.getenv("DIALOO_TEST_MYSQL_URL"),
        System.getenv("DIALOO_TEST_MYSQL_USER"), System.getenv("DIALOO_TEST_MYSQL_PASSWORD"));
    Flyway.configure().dataSource(source).locations("classpath:db/migration").load().migrate();
    db = new JdbcTemplate(source);
    sql = new Sql(db);
    var audit = new AuditService(db);
    providers = new ProviderController(db, me, sql, mock(NotificationService.class), null);
    offers = new ServicePricingController(db, me, mock(PermissionService.class), audit, mock(NotificationService.class));
    categories = new PartnerCategoryController(db, me, audit);
    pricing = new PricingService(db, null);
    onboarding = new PartnerOnboardingController(db, me);
    admin = new AdminPartnerOfferingsController(db, me, mock(PermissionService.class), audit, mock(NotificationService.class));
    when(me.id(any())).thenAnswer(call -> Long.parseLong(((Authentication) call.getArgument(0)).getName()));
    when(me.row(anyLong())).thenReturn(Map.of("full_name", "Fixture Partner", "phone", "9000000000"));
  }

  private static String unique() { return UUID.randomUUID().toString().replace("-", "").substring(0, 12); }
  private static long user() {
    return sql.insert("INSERT INTO users(full_name,phone,password_hash) VALUES(?,?,?)", "Fixture Partner",
        "9" + String.format(Locale.ROOT, "%09d", RANDOM.nextInt(1_000_000_000)), "$2a$04$fixture");
  }
  private static Authentication actor(long userId) {
    return new UsernamePasswordAuthenticationToken(String.valueOf(userId), null, List.of(new SimpleGrantedAuthority("ACTOR_PROVIDER")));
  }
  private static long category() { String s = unique(); return sql.insert("INSERT INTO categories(name,slug) VALUES(?,?)", s, s); }
  private static long service(long category, String pricingType, String basePrice, boolean qualification) {
    String s = unique();
    long id = sql.insert("INSERT INTO services(category_id,name,slug,base_price,duration_minutes) VALUES(?,?,?,?,60)", category, s, s, new BigDecimal(basePrice));
    db.update("UPDATE services SET pricing_type=?, requires_qualification=?, min_billable_minutes=IF(?='HOURLY',60,NULL), estimated_billable_minutes=IF(?='HOURLY',60,NULL), billing_increment_minutes=IF(?='HOURLY',30,NULL) WHERE id=?",
        pricingType, qualification, pricingType, pricingType, pricingType, id);
    return id;
  }
  private static long apply(long userId, long primary, List<Long> extra, List<Long> services) {
    var r = new ProviderController.Apply("Fixture " + unique(), primary, "Fixture", "Fixture address", "Fixture city",
        new BigDecimal("199"), 4, services, false, null, null, extra);
    long provider = ((Number) providers.apply(r, actor(userId)).get("providerId")).longValue();
    db.update("UPDATE providers SET status='APPROVED' WHERE id=?", provider);
    return provider;
  }
  private static boolean bookable(long provider, long service) {
    return db.queryForObject("SELECT COUNT(*) FROM v_bookable_service_offers WHERE provider_id=? AND service_id=?", Integer.class, provider, service) == 1;
  }
  private static long version(long provider, long service) {
    return db.queryForObject("SELECT pricing_version FROM provider_services WHERE provider_id=? AND service_id=?", Long.class, provider, service);
  }

  @Test
  void partnerAppliesInSeveralCategoriesAndOnlyCatalogueServicesOfThoseAreAdded() {
    long cleaning = category(), plumbing = category(), other = category();
    long deepClean = service(cleaning, "FIXED_PRICE", "300", false);
    long leakFix = service(plumbing, "HOURLY", "250", false);
    long gasLine = service(plumbing, "INSPECTION_QUOTE", "150", true);
    long notChosen = service(other, "FIXED_PRICE", "500", false);
    long uid = user();
    long provider = apply(uid, cleaning, List.of(plumbing), List.of(deepClean, leakFix, gasLine, notChosen));

    var rows = db.queryForList("SELECT category_id,is_primary FROM provider_categories WHERE provider_id=? AND status='ACTIVE' ORDER BY is_primary DESC", provider);
    assertEquals(2, rows.size());
    assertEquals(cleaning, ((Number) rows.get(0).get("category_id")).longValue());
    assertEquals(cleaning, db.queryForObject("SELECT category_id FROM providers WHERE id=?", Long.class, provider), "primary kept for older clients");
    var models = db.queryForMap("SELECT GROUP_CONCAT(service_id,':',pricing_model ORDER BY service_id) AS m, COUNT(*) AS n FROM provider_services WHERE provider_id=?", provider);
    assertEquals(3L, ((Number) models.get("n")).longValue(), "a service outside the chosen categories is ignored");
    assertEquals(deepClean + ":FIXED," + leakFix + ":PER_HOUR," + gasLine + ":INSPECTION", models.get("m"));

    assertTrue(bookable(provider, deepClean));
    assertFalse(bookable(provider, leakFix), "non-fixed services start switched off for the partner to price");
    assertFalse(bookable(provider, gasLine));

    var list = offers.partnerOffers(actor(uid));
    assertTrue(list.stream().anyMatch(r -> ((Number) r.get("id")).longValue() == leakFix), "services of every category are listed");
    assertTrue(list.stream().noneMatch(r -> ((Number) r.get("id")).longValue() == notChosen));
    var gas = list.stream().filter(r -> ((Number) r.get("id")).longValue() == gasLine).findFirst().orElseThrow();
    assertEquals(List.of("INSPECTION", "CUSTOM_QUOTE"), gas.get("allowed_pricing_models"));
    assertEquals("PENDING", gas.get("qualification_status"));

    // Enabling a service that needs a verified qualification does not make it bookable yet.
    offers.storeOffer(gasLine, new ServicePricingController.Offer(new BigDecimal("150"), true), actor(uid));
    assertFalse(bookable(provider, gasLine));
    db.update("UPDATE provider_services SET qualification_status='VERIFIED' WHERE provider_id=? AND service_id=?", provider, gasLine);
    assertTrue(bookable(provider, gasLine));
  }

  @Test
  void partnerPricingModelAndVisitChargeAreCheckedAndPricedOnTheServer() {
    long cleaning = category();
    long deepClean = service(cleaning, "FIXED_PRICE", "300", false);
    long uid = user();
    long provider = apply(uid, cleaning, null, List.of(deepClean));
    long before = version(provider, deepClean);

    var bad = assertThrows(IllegalArgumentException.class, () -> offers.storeOffer(deepClean,
        new ServicePricingController.Offer(new BigDecimal("400"), true, "PER_HOUR", null, null, null, null, null, null), actor(uid)));
    assertEquals("This pricing model does not fit this service.", bad.getMessage());
    assertThrows(IllegalArgumentException.class, () -> offers.storeOffer(deepClean,
        new ServicePricingController.Offer(new BigDecimal("400"), true, null, new BigDecimal("6000"), null, null, null, null, null), actor(uid)));

    var saved = offers.storeOffer(deepClean, new ServicePricingController.Offer(new BigDecimal("400"), true, "STARTING_FROM",
        new BigDecimal("50"), 90, true, "  Includes kitchen  ", 6, true), actor(uid));
    assertEquals(Boolean.TRUE, saved.get("bookable"));
    assertTrue(version(provider, deepClean) > before, "a price change moves the offer version, so old quotes expire");
    var row = db.queryForMap("SELECT pricing_model,visit_charge,duration_minutes,materials_included,notes,experience_years FROM provider_services WHERE provider_id=? AND service_id=?", provider, deepClean);
    assertEquals("STARTING_FROM", row.get("pricing_model"));
    assertEquals(0, new BigDecimal("50").compareTo((BigDecimal) row.get("visit_charge")));
    assertEquals("Includes kitchen", row.get("notes"));

    var quote = pricing.quote(provider, deepClean, uid + 1, null);
    assertEquals(0, new BigDecimal("400").compareTo(quote.serviceAmount()));
    assertEquals(0, new BigDecimal("50").compareTo(quote.visitFee()), "the partner's visit charge is part of the server quote");
    assertEquals(0, new BigDecimal("450").compareTo(quote.total()));

    // An older app sends only price and enabled: the partner's other details are kept.
    long v = version(provider, deepClean);
    offers.storeOffer(deepClean, new ServicePricingController.Offer(new BigDecimal("400"), true), actor(uid));
    assertEquals(v, version(provider, deepClean), "nothing priced changed");
    var kept = db.queryForMap("SELECT pricing_model,visit_charge,notes FROM provider_services WHERE provider_id=? AND service_id=?", provider, deepClean);
    assertEquals("STARTING_FROM", kept.get("pricing_model"));
    assertEquals(0, new BigDecimal("50").compareTo((BigDecimal) kept.get("visit_charge")));
    assertEquals("Includes kitchen", kept.get("notes"));

    // Switching the offer to "unavailable" hides it without losing it; removing it deletes the offer.
    offers.storeOffer(deepClean, new ServicePricingController.Offer(new BigDecimal("400"), true, null, null, null, null, null, null, false), actor(uid));
    assertFalse(bookable(provider, deepClean));
    offers.removeOffer(deepClean, actor(uid));
    assertEquals(0, db.queryForObject("SELECT COUNT(*) FROM provider_services WHERE provider_id=?", Integer.class, provider));
    assertThrows(IllegalArgumentException.class, () -> offers.removeOffer(deepClean, actor(uid)));
  }

  @Test
  void switchingACategoryOffHidesItsOffersAndKeepsThePrices() {
    long cleaning = category(), plumbing = category();
    long deepClean = service(cleaning, "FIXED_PRICE", "300", false);
    long tapFix = service(plumbing, "FIXED_PRICE", "200", false);
    long uid = user();
    long provider = apply(uid, cleaning, List.of(plumbing), List.of(deepClean, tapFix));
    assertTrue(bookable(provider, tapFix));

    categories.choose(new PartnerCategoryController.Choice(List.of(cleaning), null), actor(uid));
    assertFalse(bookable(provider, tapFix), "an offer outside the partner's active categories is not bookable");
    assertThrows(IllegalArgumentException.class, () -> offers.storeOffer(tapFix, new ServicePricingController.Offer(new BigDecimal("210"), true), actor(uid)));
    assertEquals(1, db.queryForObject("SELECT COUNT(*) FROM provider_services WHERE provider_id=? AND service_id=?", Integer.class, provider, tapFix), "price kept");

    var result = categories.choose(new PartnerCategoryController.Choice(List.of(cleaning, plumbing), plumbing), actor(uid));
    assertEquals(plumbing, ((Number) result.get("primaryCategoryId")).longValue());
    assertTrue(bookable(provider, tapFix));
    assertEquals(plumbing, db.queryForObject("SELECT category_id FROM providers WHERE id=?", Long.class, provider), "the primary category follows for older clients");
    assertEquals(1, db.queryForObject("SELECT COUNT(*) FROM provider_categories WHERE provider_id=? AND is_primary=TRUE", Integer.class, provider));

    assertThrows(IllegalArgumentException.class, () -> categories.choose(new PartnerCategoryController.Choice(List.of(cleaning), plumbing), actor(uid)));
    var listed = categories.list(actor(uid));
    assertEquals(2, listed.stream().filter(r -> Boolean.TRUE.equals(r.get("selected")) || Integer.valueOf(1).equals(r.get("selected"))
        || Long.valueOf(1).equals(r.get("selected"))).count());
  }

  private static jakarta.servlet.http.HttpServletRequest req() {
    var r = mock(jakarta.servlet.http.HttpServletRequest.class);
    when(r.getRemoteAddr()).thenReturn("127.0.0.1");
    return r;
  }

  @Test
  void onboardingDraftIsSavedResumedAndClearedOnSubmitWithPartnerPricing() throws Exception {
    long cleaning = category();
    long deepClean = service(cleaning, "FIXED_PRICE", "300", false);
    db.update("UPDATE services SET min_partner_price=100, max_partner_price=900 WHERE id=?", deepClean);
    long uid = user();
    assertNull(onboarding.progress(actor(uid)).get("step"));
    onboarding.save(new PartnerOnboardingController.Draft(6, JSON.readTree("{\"businessName\":\"Ramesh\",\"categoryIds\":[" + cleaning + "]}")), actor(uid));
    var resumed = onboarding.progress(actor(uid));
    assertEquals(6, ((Number) resumed.get("step")).intValue());
    assertEquals("Ramesh", ((com.fasterxml.jackson.databind.JsonNode) resumed.get("data")).get("businessName").asText());
    assertThrows(IllegalArgumentException.class, () -> onboarding.save(new PartnerOnboardingController.Draft(6, JSON.readTree("[1]")), actor(uid)));
    var catalog = onboarding.catalog(List.of(cleaning));
    assertEquals(List.of("FIXED", "STARTING_FROM"), catalog.getFirst().get("allowed_pricing_models"));

    var outside = new ProviderController.OfferDraft(deepClean, new BigDecimal("50"), true, "FIXED", null, null, null, null, null);
    var tooLow = new ProviderController.Apply("Ramesh Works", cleaning, null, "Main road", "Fixture city", new BigDecimal("0"), 2,
        List.of(deepClean), false, null, null, null, List.of(outside), null);
    assertThrows(IllegalArgumentException.class, () -> providers.apply(tooLow, actor(uid)));
    db.update("DELETE FROM provider_categories WHERE provider_id IN (SELECT id FROM providers WHERE user_id=?)", uid); // direct calls have no transaction proxy
    db.update("DELETE FROM provider_services WHERE provider_id IN (SELECT id FROM providers WHERE user_id=?)", uid);
    db.update("DELETE FROM providers WHERE user_id=?", uid);

    var offer = new ProviderController.OfferDraft(deepClean, new BigDecimal("450"), true, "STARTING_FROM", new BigDecimal("40"), 120, true, "Kitchen + 2 rooms", 7);
    var apply = new ProviderController.Apply("Ramesh Works", cleaning, null, "Main road", "Fixture city", new BigDecimal("0"), 2,
        List.of(deepClean), false, null, null, null, List.of(offer), new BigDecimal("12.5"));
    long provider = ((Number) providers.apply(apply, actor(uid)).get("providerId")).longValue();
    var row = db.queryForMap("SELECT price,pricing_model,visit_charge,duration_minutes,experience_years,offer_enabled FROM provider_services WHERE provider_id=?", provider);
    assertEquals(0, new BigDecimal("450").compareTo((BigDecimal) row.get("price")));
    assertEquals("STARTING_FROM", row.get("pricing_model"));
    assertEquals(0, new BigDecimal("40").compareTo((BigDecimal) row.get("visit_charge")));
    assertEquals(7, ((Number) row.get("experience_years")).intValue());
    assertEquals(0, new BigDecimal("12.5").compareTo(db.queryForObject("SELECT service_radius_km FROM providers WHERE id=?", BigDecimal.class, provider)));
    assertEquals(0, db.queryForObject("SELECT COUNT(*) FROM partner_onboarding_progress WHERE user_id=?", Integer.class, uid), "the draft is cleared on submit");
    assertNotNull(onboarding.progress(actor(uid)).get("provider"));
    assertThrows(IllegalArgumentException.class, () -> onboarding.save(new PartnerOnboardingController.Draft(4, JSON.readTree("{}")), actor(uid)));
  }

  @Test
  void adminVerifiesQualificationsPausesOffersAndCategoriesAndMonitorsPrices() {
    long electrical = category(), gas = category();
    long fanFix = service(electrical, "FIXED_PRICE", "200", false);
    long gasLine = service(gas, "INSPECTION_QUOTE", "150", true);
    db.update("UPDATE services SET min_partner_price=100, max_partner_price=300 WHERE id=?", fanFix);
    long uid = user();
    long provider = apply(uid, electrical, List.of(gas), List.of(fanFix, gasLine));
    offers.storeOffer(gasLine, new ServicePricingController.Offer(new BigDecimal("150"), true), actor(uid));
    assertFalse(bookable(provider, gasLine));
    long adminUser = user();

    var queue = admin.partnerOfferings(gasLine, null, "PENDING_QUALIFICATION", 0, 25, actor(adminUser));
    assertEquals(1, ((Number) queue.get("total")).intValue());
    assertThrows(IllegalArgumentException.class, () -> admin.reviewOffer(provider, gasLine, new AdminPartnerOfferingsController.OfferReview("REJECTED", null, null), actor(adminUser), req()),
        "a rejection needs a reason");
    var verified = admin.reviewOffer(provider, gasLine, new AdminPartnerOfferingsController.OfferReview("VERIFIED", null, null), actor(adminUser), req());
    assertEquals(Boolean.TRUE, verified.get("bookable"));
    assertEquals(adminUser, db.queryForObject("SELECT qualification_reviewed_by FROM provider_services WHERE provider_id=? AND service_id=?", Long.class, provider, gasLine));

    long before = version(provider, fanFix);
    admin.reviewOffer(provider, fanFix, new AdminPartnerOfferingsController.OfferReview(null, "Customer complaints", false), actor(adminUser), req());
    assertFalse(bookable(provider, fanFix));
    assertTrue(version(provider, fanFix) > before, "pausing expires quotes made before it");
    assertEquals(0, new BigDecimal("200").compareTo(db.queryForObject("SELECT price FROM provider_services WHERE provider_id=? AND service_id=?", BigDecimal.class, provider, fanFix)), "the Admin never changes the partner's price");
    admin.reviewOffer(provider, fanFix, new AdminPartnerOfferingsController.OfferReview(null, null, true), actor(adminUser), req());
    assertTrue(bookable(provider, fanFix));

    assertThrows(IllegalArgumentException.class, () -> admin.categoryStatus(provider, electrical, new AdminPartnerOfferingsController.CategoryStatus("INACTIVE", null), actor(adminUser), req()),
        "the main category cannot be paused");
    admin.categoryStatus(provider, gas, new AdminPartnerOfferingsController.CategoryStatus("INACTIVE", "Licence expired"), actor(adminUser), req());
    assertFalse(bookable(provider, gasLine));
    var sheet = admin.offerings(provider, actor(adminUser));
    assertEquals(2, ((List<?>) sheet.get("categories")).size());
    assertEquals(2, ((List<?>) sheet.get("offerings")).size());

    db.update("UPDATE provider_services SET price=350 WHERE provider_id=? AND service_id=?", provider, fanFix);
    var monitor = admin.pricingMonitor(electrical, actor(adminUser)).stream().filter(r -> ((Number) r.get("id")).longValue() == fanFix).findFirst().orElseThrow();
    assertEquals(1, ((Number) monitor.get("offers")).intValue());
    assertEquals(1, ((Number) monitor.get("out_of_range")).intValue());
    assertEquals(1, ((Number) admin.partnerOfferings(fanFix, null, "OUT_OF_RANGE", 0, 25, actor(adminUser)).get("total")).intValue());
    assertThrows(IllegalArgumentException.class, () -> admin.partnerOfferings(null, null, "BOGUS", 0, 25, actor(adminUser)));
  }

  /** V57 keeps every partner's primary category, adds the categories of offers they already had, and keeps those offers bookable. */
  @Test
  void migrationBackfillsCategoriesAndPricingModelsWithoutChangingBookability() {
    withDisposableSchema("v57", source -> {
      Flyway.configure().dataSource(source).locations("classpath:db/migration").target("56").load().migrate();
      var s = new JdbcTemplate(source);
      var q = new Sql(s);
      long a = q.insert("INSERT INTO categories(name,slug) VALUES('A','a')");
      long b = q.insert("INSERT INTO categories(name,slug) VALUES('B','b')");
      long fixed = q.insert("INSERT INTO services(category_id,name,slug,base_price) VALUES(?,'Fixed','fixed',100)", a);
      long hourly = q.insert("INSERT INTO services(category_id,name,slug,base_price,pricing_type,min_billable_minutes,estimated_billable_minutes,billing_increment_minutes) VALUES(?,'Hourly','hourly',100,'HOURLY',60,60,30)", b);
      long u = q.insert("INSERT INTO users(full_name,phone,password_hash) VALUES('P Q','9000000011','$2a$04$x')");
      long p = q.insert("INSERT INTO providers(user_id,business_name,category_id,address,city,public_id,status) VALUES(?,'Biz',?,'Addr','City','DL-TMIGRATE01','APPROVED')", u, a);
      s.update("INSERT INTO provider_services(provider_id,service_id,price,offer_enabled) VALUES(?,?,120,TRUE),(?,?,150,TRUE)", p, fixed, p, hourly);
      int bookableBefore = s.queryForObject("SELECT COUNT(*) FROM v_bookable_service_offers WHERE provider_id=?", Integer.class, p);

      Flyway.configure().dataSource(source).locations("classpath:db/migration").load().migrate();
      var cats = s.queryForList("SELECT category_id,is_primary,source FROM provider_categories WHERE provider_id=? ORDER BY category_id", p);
      assertEquals(2, cats.size());
      assertEquals("LEGACY_PRIMARY", cats.get(0).get("source"));
      assertEquals("LEGACY_OFFER", cats.get(1).get("source"));
      assertEquals("FIXED", s.queryForObject("SELECT pricing_model FROM provider_services WHERE service_id=?", String.class, fixed));
      assertEquals("PER_HOUR", s.queryForObject("SELECT pricing_model FROM provider_services WHERE service_id=?", String.class, hourly));
      assertEquals(bookableBefore, s.queryForObject("SELECT COUNT(*) FROM v_bookable_service_offers WHERE provider_id=?", Integer.class, p));
      assertEquals(0, new BigDecimal("120").compareTo(s.queryForObject("SELECT price FROM provider_services WHERE service_id=?", BigDecimal.class, fixed)), "prices untouched");
    });
  }

  private static void withDisposableSchema(String purpose, Consumer<DriverManagerDataSource> body) {
    String base = System.getenv("DIALOO_TEST_MYSQL_URL");
    String user = System.getenv("DIALOO_TEST_MYSQL_USER");
    String password = System.getenv("DIALOO_TEST_MYSQL_PASSWORD");
    byte[] b = new byte[4]; RANDOM.nextBytes(b);
    String schema = "dialoo_r13_" + purpose + "_" + HexFormat.of().formatHex(b);
    var admin = new JdbcTemplate(new DriverManagerDataSource(base, user, password));
    admin.execute("CREATE DATABASE " + schema + " CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci");
    try {
      body.accept(new DriverManagerDataSource(base.replaceFirst("/dialoo_r13_[a-z0-9_]+", "/" + schema), user, password));
    } finally {
      admin.execute("DROP DATABASE " + schema);
    }
  }
}
