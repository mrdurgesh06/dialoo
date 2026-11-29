package com.narayanix.dialoo.service;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Customer address book + the customer's confirmed service location.
 * Every method takes the customer id derived from the authenticated principal (never from the request) and only ever touches that customer's rows.
 * Default-address changes run in ONE transaction under a row lock, and the database itself refuses a second default (uq_ca_one_default, V17).
 * Bookings keep their own immutable address snapshot, so nothing here can change an existing booking.
 */
@Service
public class AddressService {
  public static final int MAX_ADDRESSES = 10;
  static final int DUPLICATE_WINDOW_SECONDS = 15;
  private static final String COLS = "id,label,custom_label,address_line,is_default,latitude,longitude,place_id,house_no,building,landmark,locality,city,district,state,pincode,country,contact_name,contact_phone,partner_instructions,needs_confirmation";

  /** Everything the client may send for an address. All coordinates/ids are optional; validation lives in {@link AddressRules}. */
  public record Draft(String label, String customLabel, String addressLine, Boolean isDefault, Double latitude, Double longitude, String placeId,
                      String houseNo, String building, String landmark, String locality, String city, String district, String state, String pincode, String country,
                      String contactName, String contactPhone, String partnerInstructions) {}

  /** The customer's confirmed browsing / booking area. */
  public record Selected(Double latitude, Double longitude, String precision, String source, Long savedAddressId, Long cityId, String placeId, String label) {}

  private final JdbcTemplate db; private final Sql sql;
  private final RequestThrottle writes = new RequestThrottle(40, 60_000);
  public AddressService(JdbcTemplate db, Sql sql) { this.db = db; this.sql = sql; }

  public List<Map<String, Object>> list(long uid) {
    return db.queryForList("SELECT " + COLS + " FROM customer_addresses WHERE user_id=? AND deleted_at IS NULL ORDER BY is_default DESC,id DESC", uid);
  }

  @Transactional
  public Map<String, Object> create(long uid, Draft d) {
    writes.check("u" + uid, "Too many address changes. Please wait a minute.");
    Draft v = validate(d);
    List<Map<String, Object>> mine = db.queryForList("SELECT id,address_line,latitude,longitude,TIMESTAMPDIFF(SECOND,created_at,UTC_TIMESTAMP()) AS age_s FROM customer_addresses WHERE user_id=? AND deleted_at IS NULL ORDER BY id DESC FOR UPDATE", uid);
    // double tap / retry: the same address saved again within seconds returns the row that already exists
    for (Map<String, Object> m : mine) {
      Number age = (Number) m.get("age_s");
      if (age != null && age.longValue() >= 0 && age.longValue() < DUPLICATE_WINDOW_SECONDS
          && v.addressLine().equalsIgnoreCase(String.valueOf(m.get("address_line")))
          && AddressRules.samePlace(v.latitude(), v.longitude(), num(m.get("latitude")), num(m.get("longitude"))))
        return Map.of("id", ((Number) m.get("id")).longValue(), "duplicate", true);
    }
    if (mine.size() >= MAX_ADDRESSES) throw new IllegalArgumentException("You can save up to " + MAX_ADDRESSES + " addresses.");
    boolean def = Boolean.TRUE.equals(v.isDefault()) || mine.isEmpty();
    if (def) db.update("UPDATE customer_addresses SET is_default=FALSE WHERE user_id=? AND is_default=TRUE", uid);
    long id = sql.insert("INSERT INTO customer_addresses(user_id,label,custom_label,address_line,is_default,latitude,longitude,place_id,house_no,building,landmark,locality,city,district,state,pincode,country,contact_name,contact_phone,partner_instructions,needs_confirmation,updated_at) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,UTC_TIMESTAMP())",
      uid, v.label(), v.customLabel(), v.addressLine(), def, v.latitude(), v.longitude(), v.placeId(), v.houseNo(), v.building(), v.landmark(), v.locality(), v.city(), v.district(), v.state(), v.pincode(), v.country(),
      v.contactName(), v.contactPhone(), v.partnerInstructions(), v.latitude() == null);
    return Map.of("id", id);
  }

  @Transactional
  public Map<String, Object> update(long uid, long id, Draft d) {
    writes.check("u" + uid, "Too many address changes. Please wait a minute.");
    Draft v = validate(d);
    lockOwned(uid, id);
    if (Boolean.TRUE.equals(v.isDefault())) db.update("UPDATE customer_addresses SET is_default=FALSE WHERE user_id=? AND is_default=TRUE AND id<>?", uid, id);
    db.update("UPDATE customer_addresses SET label=?,custom_label=?,address_line=?,is_default=IF(?,TRUE,is_default),latitude=?,longitude=?,place_id=?,house_no=?,building=?,landmark=?,locality=?,city=?,district=?,state=?,pincode=?,country=?,contact_name=?,contact_phone=?,partner_instructions=?,needs_confirmation=?,updated_at=UTC_TIMESTAMP() WHERE id=? AND user_id=? AND deleted_at IS NULL",
      v.label(), v.customLabel(), v.addressLine(), Boolean.TRUE.equals(v.isDefault()), v.latitude(), v.longitude(), v.placeId(), v.houseNo(), v.building(), v.landmark(), v.locality(), v.city(), v.district(), v.state(), v.pincode(), v.country(),
      v.contactName(), v.contactPhone(), v.partnerInstructions(), v.latitude() == null, id, uid);
    return Map.of("id", id);   // bookings keep their own copy of the address and coordinates, so this never changes an existing booking
  }

  @Transactional
  public Map<String, Object> setDefault(long uid, long id) {
    writes.check("u" + uid, "Too many address changes. Please wait a minute.");
    lockOwned(uid, id);
    db.update("UPDATE customer_addresses SET is_default=FALSE WHERE user_id=? AND is_default=TRUE AND id<>?", uid, id);
    db.update("UPDATE customer_addresses SET is_default=TRUE,updated_at=UTC_TIMESTAMP() WHERE id=? AND user_id=? AND deleted_at IS NULL", id, uid);
    return Map.of("id", id, "default", true);
  }

  /** Soft delete. A deleted default hands the default to the newest remaining address, so the customer is never left without one by accident. */
  @Transactional
  public Map<String, Object> delete(long uid, long id) {
    writes.check("u" + uid, "Too many address changes. Please wait a minute.");
    List<Map<String, Object>> row = db.queryForList("SELECT id,is_default FROM customer_addresses WHERE id=? AND user_id=? AND deleted_at IS NULL FOR UPDATE", id, uid);
    if (row.isEmpty()) throw new IllegalArgumentException("Address not found");
    boolean wasDefault = truthy(row.get(0).get("is_default"));
    db.update("UPDATE customer_addresses SET deleted_at=UTC_TIMESTAMP(), is_default=FALSE WHERE id=? AND user_id=?", id, uid);
    db.update("UPDATE customer_selected_location SET saved_address_id=NULL WHERE user_id=? AND saved_address_id=?", uid, id);
    Long promoted = null;
    if (wasDefault) {
      List<Long> next = db.queryForList("SELECT id FROM customer_addresses WHERE user_id=? AND deleted_at IS NULL ORDER BY id DESC LIMIT 1", Long.class, uid);
      if (!next.isEmpty()) { promoted = next.get(0); db.update("UPDATE customer_addresses SET is_default=TRUE WHERE id=? AND user_id=?", promoted, uid); }
    }
    Map<String, Object> out = new LinkedHashMap<>(); out.put("deleted", true); out.put("newDefaultId", promoted);
    return out;
  }

  // ---- confirmed service location ----
  public Map<String, Object> getSelected(long uid) {
    List<Map<String, Object>> r = db.queryForList("SELECT latitude,longitude,precision_level AS `precision`,source,saved_address_id AS savedAddressId,city_id AS cityId,place_id AS placeId,label,updated_at AS updatedAt FROM customer_selected_location WHERE user_id=?", uid);
    return r.isEmpty() ? Map.of() : r.get(0);
  }

  @Transactional
  public Map<String, Object> saveSelected(long uid, Selected s) {
    writes.check("u" + uid, "Too many location changes. Please wait a minute.");
    if (s.latitude() == null || s.longitude() == null || !AddressRules.validCoordinates(s.latitude(), s.longitude())) throw new IllegalArgumentException("Invalid coordinates");
    String precision = "AREA".equalsIgnoreCase(s.precision()) ? "AREA" : "PIN";
    String source = switch (String.valueOf(s.source()).toUpperCase()) { case "SAVED" -> "SAVED"; case "GPS" -> "GPS"; case "SEARCH" -> "SEARCH"; case "CITY" -> "CITY"; default -> "MAP"; };
    Long savedId = s.savedAddressId();
    if (savedId != null && db.queryForList("SELECT id FROM customer_addresses WHERE id=? AND user_id=? AND deleted_at IS NULL", Long.class, savedId, uid).isEmpty()) savedId = null;   // never link another customer's address
    Long cityId = s.cityId();
    if (cityId != null && db.queryForList("SELECT id FROM cities WHERE id=?", Long.class, cityId).isEmpty()) cityId = null;
    db.update("INSERT INTO customer_selected_location(user_id,latitude,longitude,precision_level,source,saved_address_id,city_id,place_id,label,updated_at) VALUES(?,?,?,?,?,?,?,?,?,UTC_TIMESTAMP()) " +
      "ON DUPLICATE KEY UPDATE latitude=VALUES(latitude),longitude=VALUES(longitude),precision_level=VALUES(precision_level),source=VALUES(source),saved_address_id=VALUES(saved_address_id),city_id=VALUES(city_id),place_id=VALUES(place_id),label=VALUES(label),updated_at=UTC_TIMESTAMP()",
      uid, s.latitude(), s.longitude(), precision, source, savedId, cityId, AddressRules.clean(s.placeId(), 255), AddressRules.clean(s.label(), 40));
    return getSelected(uid);
  }

  public Map<String, Object> clearSelected(long uid) {
    db.update("DELETE FROM customer_selected_location WHERE user_id=?", uid);
    return Map.of("cleared", true);
  }

  // ---- helpers ----
  private void lockOwned(long uid, long id) {
    if (db.queryForList("SELECT id FROM customer_addresses WHERE user_id=? AND deleted_at IS NULL ORDER BY id FOR UPDATE", Long.class, uid).stream().noneMatch(x -> x == id))
      throw new IllegalArgumentException("Address not found");
  }

  /** Server-side validation and normalisation (the client validates too, but is never trusted). */
  static Draft validate(Draft d) {
    String label = d.label() == null ? "HOME" : d.label().toUpperCase();
    if (!AddressRules.LABELS.contains(label)) throw new IllegalArgumentException("Unknown address label");
    String line = AddressRules.clean(d.addressLine(), 255);
    if (line == null || line.length() < 5) throw new IllegalArgumentException("Please enter the full address.");
    if (!AddressRules.validCoordinates(d.latitude(), d.longitude())) throw new IllegalArgumentException("Invalid coordinates");
    String pin = AddressRules.clean(d.pincode(), 10);
    if (pin != null && !AddressRules.validPincode(pin)) throw new IllegalArgumentException("Enter a valid 6-digit PIN code.");
    String phone = null;
    if (d.contactPhone() != null && !d.contactPhone().isBlank()) {
      phone = AddressRules.normalizeMobile(d.contactPhone());
      if (phone == null) throw new IllegalArgumentException("Enter a valid 10-digit mobile number.");
    }
    String custom = "OTHER".equals(label) ? AddressRules.clean(d.customLabel(), 40) : null;
    return new Draft(label, custom, line, d.isDefault(), d.latitude(), d.longitude(), AddressRules.clean(d.placeId(), 255),
      AddressRules.clean(d.houseNo(), 60), AddressRules.clean(d.building(), 160), AddressRules.clean(d.landmark(), 120), AddressRules.clean(d.locality(), 120), AddressRules.clean(d.city(), 100),
      AddressRules.clean(d.district(), 80), AddressRules.clean(d.state(), 80), pin, AddressRules.clean(d.country(), 60),
      AddressRules.clean(d.contactName(), 120), phone, AddressRules.cleanInstructions(d.partnerInstructions(), 300));
  }

  private static boolean truthy(Object o) { return o instanceof Boolean b ? b : o instanceof Number n && n.intValue() != 0; }
  private static Double num(Object o) { return o instanceof Number n ? n.doubleValue() : null; }
}
