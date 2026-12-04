package com.narayanix.dialoo.service;

import java.util.LinkedHashMap;
import com.narayanix.dialoo.media.FeatureMedia;
import com.narayanix.dialoo.media.FeatureMedia.Purpose;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ComplaintService {
  private static final Set<String> ACTIVE = Set.of("OPEN", "UNDER_REVIEW", "AWAITING_CUSTOMER", "AWAITING_PARTNER", "REOPENED");
  private final JdbcTemplate db;
  private final FeatureMedia media;
  private final Sql sql;
  private final NotificationService notifications;

  ComplaintService(JdbcTemplate db, Sql sql, NotificationService notifications, FeatureMedia media) {
    this.media = media;
    this.db = db;
    this.sql = sql;
    this.notifications = notifications;
  }

  private record Parties(long customer, long partner) {
    boolean includes(long id, String role) {
      return "PROVIDER".equals(role) ? partner == id : customer == id;
    }
  }

  private Parties parties(long booking, Long user, String actor) {
    var rows = db.query("""
        SELECT b.customer_id,p.user_id FROM bookings b JOIN providers p ON p.id=b.provider_id
        WHERE b.id=?
        """, (row, index) -> new Parties(row.getLong(1), row.getLong(2)), booking);
    if (rows.isEmpty() || user != null && !rows.getFirst().includes(user, actor)) {
      throw new ForbiddenException("You cannot access complaints for this booking.");
    }
    return rows.getFirst();
  }

  private Map<String, Object> ticket(long id, boolean lock) {
    return db.queryForMap("SELECT * FROM booking_complaints WHERE id=?" + (lock ? " FOR UPDATE" : ""), id);
  }

  private static long id(Map<String, Object> row, String key) {
    return ((Number) row.get(key)).longValue();
  }

  private static Map<String, Object> publicTicket(Map<String, Object> row) {
    Map<String, Object> result = new LinkedHashMap<>(row);
    result.remove("reporter_id");
    result.remove("assigned_admin_id");
    return result;
  }

  public List<Map<String, Object>> listForBooking(long booking, long viewer, String actor) {
    parties(booking, viewer, actor);
    return db.queryForList("SELECT * FROM booking_complaints WHERE booking_id=? ORDER BY id DESC LIMIT 50", booking)
        .stream().map(ComplaintService::publicTicket).toList();
  }

  public List<Map<String, Object>> adminList(String status, String query, int page) {
    int offset = Math.clamp(page, 0, 20_000) * 25;
    String term = query == null ? "" : query.strip();
    return db.queryForList("""
        SELECT id,ticket_number,booking_id,subject,category,status,priority,assigned_admin_id,updated_at
        FROM booking_complaints WHERE (? IS NULL OR status=?)
          AND (LOCATE(?,ticket_number)>0 OR LOCATE(?,subject)>0 OR ?='')
        ORDER BY updated_at DESC,id DESC LIMIT 25 OFFSET ?
        """, status, status, term, term, term, offset);
  }

  @Transactional
  public Map<String, Object> create(long booking, long reporter, String actor, String category, String subject, String description) {
    parties(booking, reporter, actor);
    String number = "DL-" + UUID.randomUUID().toString().replace("-", "").substring(0, 26).toUpperCase(java.util.Locale.ROOT);
    long id = sql.insert("""
        INSERT INTO booking_complaints(ticket_number,booking_id,reporter_id,actor,category,subject,description)
        VALUES(?,?,?,?,?,?,?)
        """, number, booking, reporter, actor, category, subject.strip(), description.strip());
    event(id, reporter, actor, "STATUS", null, "OPEN", false);
    notifications.toStaff("COMPLAINT_OPENED", "Booking complaint opened", number, "BOOKING", booking, "NORMAL");
    return publicTicket(ticket(id, false));
  }

  public Map<String, Object> detail(long id, Long viewer, String actor) {
    Map<String, Object> row = ticket(id, false);
    parties(id(row, "booking_id"), viewer, actor);
    Map<String, Object> result = viewer == null ? new LinkedHashMap<>(row) : publicTicket(row);
    result.put("timeline", db.queryForList("""
        SELECT * FROM (
          SELECT id,author_side,event_type,note,status,internal_note,created_at
          FROM complaint_timeline WHERE complaint_id=? AND (? OR internal_note=FALSE)
          ORDER BY id DESC LIMIT 300
        ) recent ORDER BY id
        """, id, viewer == null));
    result.put("evidence", media.list(Purpose.COMPLAINT, id));
    return result;
  }

  @Transactional
  public void attachEvidence(long id, long author, String actor, List<String> drafts) {
    Map<String, Object> row = ticket(id, true);
    long booking = id(row, "booking_id");
    parties(booking, author, actor);
    if (!ACTIVE.contains((String) row.get("status"))) throw new IllegalArgumentException("This complaint is no longer open for evidence.");
    media.attach(author, Purpose.COMPLAINT, id, drafts);
    db.update("UPDATE booking_complaints SET updated_at=UTC_TIMESTAMP() WHERE id=?", id);
    notifications.toStaff("COMPLAINT_EVIDENCE", "Booking complaint evidence", (String) row.get("ticket_number"), "BOOKING", booking, "NORMAL");
  }

  @Transactional
  public void reply(long id, long author, String side, String note, boolean internal) {
    Map<String, Object> row = ticket(id, true);
    boolean staff = "STAFF".equals(side);
    long booking = id(row, "booking_id");
    Parties parties = parties(booking, staff ? null : author, side);
    if (!staff && internal) throw new ForbiddenException("Internal notes require staff access.");
    if (!internal && !ACTIVE.contains((String) row.get("status"))) {
      throw new IllegalArgumentException("This complaint is no longer open for replies.");
    }
    event(id, author, side, "MESSAGE", note.strip(), null, internal);
    db.update("UPDATE booking_complaints SET updated_at=UTC_TIMESTAMP() WHERE id=?", id);
    if (!internal) {
      if (!staff) notifications.toStaff("COMPLAINT_REPLY", "Booking complaint reply", (String) row.get("ticket_number"), "BOOKING", booking, "NORMAL");
      notifyParties(parties, booking, author, (String) row.get("ticket_number"));
    }
  }

  @Transactional
  public void update(long id, long staff, String status, String priority, Long assigned, String resolution) {
    Map<String, Object> row = ticket(id, true);
    String previous = (String) row.get("status");
    if (!previous.equals(status) && !validTransition(previous, status)) {
      throw new IllegalArgumentException("Invalid complaint status transition.");
    }
    if (!previous.equals(status) && "RESOLVED".equals(status) && (resolution == null || resolution.isBlank())) {
      throw new IllegalArgumentException("Enter a resolution before resolving the complaint.");
    }
    if (assigned != null && db.queryForList("""
        SELECT u.id FROM users u JOIN role_permissions rp ON rp.role_code=u.role
        WHERE u.id=? AND u.enabled=TRUE AND u.role IN ('ADMIN','SUPER_ADMIN','SUPPORT') AND rp.permission_code='BOOKING_MANAGE'
        """, Long.class, assigned).isEmpty()) throw new IllegalArgumentException("Select an eligible staff account.");
    db.update("UPDATE booking_complaints SET status=?,priority=?,assigned_admin_id=?,updated_at=UTC_TIMESTAMP() WHERE id=?",
        status, priority, assigned, id);
    if (!previous.equals(status) || resolution != null && !resolution.isBlank()) {
      event(id, staff, "STAFF", "STATUS", resolution, status, false);
      long booking = id(row, "booking_id");
      notifyParties(parties(booking, null, "STAFF"), booking, staff, (String) row.get("ticket_number"));
    }
  }

  static boolean validTransition(String previous, String next) {
    if ("RESOLVED".equals(previous)) return Set.of("CLOSED", "REOPENED").contains(next);
    if ("CLOSED".equals(previous)) return "REOPENED".equals(next);
    return ACTIVE.contains(previous) && Set.of("UNDER_REVIEW", "AWAITING_CUSTOMER", "AWAITING_PARTNER", "RESOLVED").contains(next);
  }

  private void event(long id, long author, String side, String kind, String note, String status, boolean internal) {
    db.update("""
        INSERT INTO complaint_timeline(complaint_id,author_id,author_side,event_type,note,status,internal_note)
        VALUES(?,?,?,?,?,?,?)
        """, id, author, side, kind, note, status, internal);
  }

  private void notifyParties(Parties parties, long booking, long author, String ticketNumber) {
    if (parties.customer() != author) notifications.toUser(parties.customer(), "COMPLAINT_UPDATED",
        "Booking complaint updated", ticketNumber, "BOOKING", booking, "USER", "NORMAL");
    if (parties.partner() != author) notifications.toUser(parties.partner(), "COMPLAINT_UPDATED",
        "Booking complaint updated", ticketNumber, "BOOKING", booking, "PROVIDER", "NORMAL");
  }
}
