package com.narayanix.dialoo.service;

import java.util.List;
import java.util.UUID;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;

import static org.junit.jupiter.api.Assertions.*;

/** The batched discovery lookup must choose exactly the policy the per-service lookup chooses. */
@EnabledIfEnvironmentVariable(named = "DIALOO_TEST_MYSQL_URL", matches = "jdbc:mysql://127\\.0\\.0\\.1:33306/dialoo_r13_[a-z0-9_]+")
class DiscoveryPoliciesMySqlTest {
  private static JdbcTemplate db;

  @BeforeAll static void migrate() {
    var source = new DriverManagerDataSource(System.getenv("DIALOO_TEST_MYSQL_URL"),
        System.getenv("DIALOO_TEST_MYSQL_USER"), System.getenv("DIALOO_TEST_MYSQL_PASSWORD"));
    Flyway.configure().dataSource(source).locations("classpath:db/migration").load().migrate();
    db = new JdbcTemplate(source);
  }

  private long id(String sql, Object... args) { return db.queryForObject(sql, Long.class, args); }

  private long policy(long service, String scope, Long city, long actor, String from, String until) {
    db.update("""
        INSERT INTO service_location_price_policies(service_id,scope,anchor_city_id,center_lat,center_lng,radius_km,minimum_rate,maximum_rate,effective_from,effective_until,created_by)
        VALUES(?,?,?,?,?,?,10,900,UTC_TIMESTAMP() - INTERVAL %s,%s,?)""".formatted(from, until == null ? "NULL" : "UTC_TIMESTAMP() + INTERVAL " + until),
        service, scope, city, "AREA".equals(scope) ? 26.85 : null, "AREA".equals(scope) ? 80.95 : null, "AREA".equals(scope) ? 5 : null, actor);
    return id("SELECT MAX(id) FROM service_location_price_policies");
  }

  @Test void batchedLookupMatchesPerServiceLookupForEveryScope() {
    db.update("INSERT INTO users(full_name,phone,password_hash) VALUES('Fixture',?,'x')", UUID.randomUUID().toString().substring(0, 18));
    long actor = id("SELECT MAX(id) FROM users");
    long city = id("SELECT id FROM cities WHERE is_active=TRUE AND district_id IS NOT NULL ORDER BY id LIMIT 1");
    long otherCity = id("SELECT id FROM cities WHERE id<>? AND is_active=TRUE ORDER BY id LIMIT 1", city);
    List<Long> services = db.queryForList("SELECT id FROM services ORDER BY id LIMIT 6", Long.class);
    long cat = id("SELECT category_id FROM services WHERE id=?", services.get(0));
    // service 0: GLOBAL only; 1: GLOBAL + CITY (city wins in that city); 2: newer and older GLOBAL (newer wins);
    // 3: expired CITY + GLOBAL; 4: AREA near the pin + CITY (area wins); 5: CITY in another city only.
    long g0 = policy(services.get(0), "GLOBAL", null, actor, "2 DAY", null);
    long g1 = policy(services.get(1), "GLOBAL", null, actor, "2 DAY", null);
    long c1 = policy(services.get(1), "CITY", city, actor, "1 DAY", null);
    policy(services.get(2), "GLOBAL", null, actor, "5 DAY", null);
    long g2new = policy(services.get(2), "GLOBAL", null, actor, "1 DAY", null);
    long g3 = policy(services.get(3), "GLOBAL", null, actor, "3 DAY", null);
    db.update("INSERT INTO service_location_price_policies(service_id,scope,anchor_city_id,effective_from,effective_until,created_by) VALUES(?,?,?,UTC_TIMESTAMP()-INTERVAL 3 DAY,UTC_TIMESTAMP()-INTERVAL 1 DAY,?)",
        services.get(3), "CITY", city, actor);
    policy(services.get(4), "CITY", city, actor, "2 DAY", null);
    long a4 = policy(services.get(4), "AREA", city, actor, "1 DAY", null);
    policy(services.get(5), "CITY", otherCity, actor, "1 DAY", null);

    var pricing = new PricingService(db, null);
    for (var area : new ServiceAreaService.Area[]{null, new ServiceAreaService.Area(city, "x", 0.0, true), new ServiceAreaService.Area(otherCity, "y", 0.0, true)}) {
      for (Double[] pin : new Double[][]{{null, null}, {26.851, 80.951}, {28.6, 77.2}}) {
        var batch = pricing.discoveryPolicies(services, area, pin[0], pin[1]);
        for (long s : services) {
          var single = pricing.discoveryPolicy(s, area, pin[0], pin[1]);
          var batched = batch.get(s);
          assertEquals(single == null ? null : single.id(), batched == null ? null : batched.id(),
              "service " + s + " area " + (area == null ? null : area.cityId()) + " pin " + pin[0]);
          assertEquals(single, batched);
        }
      }
    }
    var inCity = pricing.discoveryPolicies(services, new ServiceAreaService.Area(city, "x", 0.0, true), 26.851, 80.951);
    assertEquals(g0, inCity.get(services.get(0)).id());
    assertEquals(c1, inCity.get(services.get(1)).id());
    assertEquals(g2new, inCity.get(services.get(2)).id());
    assertEquals(g3, inCity.get(services.get(3)).id());
    assertEquals(a4, inCity.get(services.get(4)).id());
    assertFalse(inCity.containsKey(services.get(5)));
    assertEquals(g1, pricing.discoveryPolicies(services, null, null, null).get(services.get(1)).id());
    assertTrue(pricing.discoveryPolicies(List.of(), null, null, null).isEmpty());
    assertNotNull(cat);
  }
}
