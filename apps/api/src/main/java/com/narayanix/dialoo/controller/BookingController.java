package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.media.BookingPhotoService;
import com.narayanix.dialoo.media.FeatureMedia;
import com.narayanix.dialoo.media.ProfileMediaService;
import com.narayanix.dialoo.service.ReviewRatings;
import com.narayanix.dialoo.service.BookingService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.NotificationService;
import com.narayanix.dialoo.service.Sql;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.math.BigDecimal;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** Customer + provider booking APIs (SRS 10.8, 10.12, 10.13). */
@RestController @RequestMapping("/api/v1")
public class BookingController {
  public record BookingCreate(@NotNull Long providerId, Long serviceId, @NotBlank @Size(max = 500) String serviceAddress, @Size(max = 1000) String description,
      String scheduledAt, String urgency, @Size(max = 30) String couponCode, @Size(max = 120) String contactName, @Size(max = 20) String contactPhone,
      @DecimalMin("-90") @DecimalMax("90") Double latitude, @DecimalMin("-180") @DecimalMax("180") Double longitude,
      @Size(max = 40) String label, @Size(max = 120) String landmark, @Size(max = 120) String locality, @Size(max = 100) String city,
      @Size(max = 80) String district, @Size(max = 80) String state, @Size(max = 10) String pincode, @Size(max = 300) String partnerInstructions, Boolean forSomeoneElse, Long sourceAddressId,
      @Size(max = BookingPhotoService.MAX_ATTACHMENTS) List<@NotBlank @Pattern(regexp = "[0-9a-f-]{36}") String> photoDraftIds, @Size(max = 2048) String quoteToken, Integer requestedMinutes, BigDecimal requestedQuantity) {}
  public record PaymentRecord(@Pattern(regexp="CASH|UPI|BANK_TRANSFER|OTHER") String method) {}
  public record StatusUpdate(@NotBlank String status, @Size(max = 255) String reason, @Pattern(regexp = "([0-9]{4})?") String startCode, @DecimalMin("0.0") BigDecimal finalAmount) {}
  public record ReviewCreate(@NotNull Long bookingId, @Min(1) @Max(5) int rating, @Size(max = 1000) String comment, @Size(max=5) List<String> drafts) {}
  public record ReplyReq(@NotBlank @Size(max = 1000) String response) {}
  public record MessageReq(@NotBlank @Size(max = 1000) String body) {}

  private static final java.util.Set<String> ACTIVE_FOR_PARTNER = java.util.Set.of("ACCEPTED", "ON_THE_WAY", "IN_PROGRESS");
  private final JdbcTemplate db; private final CurrentUser me; private final BookingService bookings; private final NotificationService notify; private final Sql sql;
  private final BookingPhotoService photos;
  private final FeatureMedia reviewMedia;
  private final ProfileMediaService profiles;
  public BookingController(JdbcTemplate db, CurrentUser me, BookingService bookings, NotificationService notify, Sql sql, BookingPhotoService photos, FeatureMedia reviewMedia,ProfileMediaService profiles) {
    this.profiles=profiles;
    this.reviewMedia = reviewMedia;
    this.photos = photos;
    this.db = db; this.me = me; this.bookings = bookings; this.notify = notify; this.sql = sql;
  }

  @Transactional
  public Map<String, Object> create(BookingCreate request, Authentication actor) {
    return create(request, null, actor);
  }

  @Transactional
  @PostMapping("/bookings") public Map<String, Object> create(@Valid @RequestBody BookingCreate r,
      @RequestHeader(value="Idempotency-Key", required=false) String key, Authentication a) {
    long ownerId = me.id(a);
    if (key != null && !key.matches("[A-Za-z0-9_-]{16,128}")) {
      throw new IllegalArgumentException("Invalid booking submission key.");
    }
    // A signed proof takes precedence over caller-controlled keys, so it cannot be replayed under a different key.
    byte[] submission = r.quoteToken() != null ? digest("proof:" + r.quoteToken()) :
        key == null ? null : digest("key:" + key);
    byte[] payload = submission == null ? null : fingerprint(r);
    db.queryForObject("SELECT id FROM users WHERE id=? FOR UPDATE", Long.class, ownerId);
    if (submission != null) {
      var prior = db.queryForList("""
          SELECT id,submission_payload,CASE WHEN created_at >= UTC_TIMESTAMP()-INTERVAL 24 HOUR THEN 1 ELSE 0 END AS retryable
          FROM bookings WHERE customer_id=? AND submission_key=? FOR UPDATE
          """, ownerId, submission);
      if (!prior.isEmpty()) {
        var original = prior.getFirst();
        if (!java.security.MessageDigest.isEqual(payload, (byte[]) original.get("submission_payload")) ||
            ((Number) original.get("retryable")).intValue() != 1) {
          throw new org.springframework.web.server.ResponseStatusException(
              org.springframework.http.HttpStatus.CONFLICT, "Booking submission key was already used.");
        }
        return bookings.detailFor(((Number) original.get("id")).longValue());
      }
    }
    List<String> draftIds = r.photoDraftIds() == null ? List.of() : r.photoDraftIds();
    photos.lockDrafts(ownerId, draftIds);
    Map<String, Object> booking = bookings.create(ownerId, new BookingService.CreateRequest(r.providerId(), r.serviceId(), r.serviceAddress(), r.description(), r.scheduledAt(),
      r.urgency(), r.couponCode(), r.contactName(), r.contactPhone(), r.latitude(), r.longitude(),
      r.label(), r.landmark(), r.locality(), r.city(), r.district(), r.state(), r.pincode(), r.partnerInstructions(), Boolean.TRUE.equals(r.forSomeoneElse()), r.sourceAddressId(), r.quoteToken()), r.requestedMinutes(), r.requestedQuantity());
    long id = ((Number) booking.get("id")).longValue();
    if (submission != null) {
      db.update("UPDATE bookings SET submission_key=?,submission_payload=? WHERE id=?", submission, payload, id);
    }
    photos.attachDrafts(ownerId, id, draftIds);
    return booking;
  }

  private static byte[] fingerprint(BookingCreate request) {
    try {
      return digest(new com.fasterxml.jackson.databind.ObjectMapper().writeValueAsString(request));
    } catch (com.fasterxml.jackson.core.JsonProcessingException ex) {
      throw new IllegalStateException("Could not encode booking submission.", ex);
    }
  }

  private static byte[] digest(String value) {
    try {
      return java.security.MessageDigest.getInstance("SHA-256")
          .digest(value.getBytes(java.nio.charset.StandardCharsets.UTF_8));
    } catch (java.security.NoSuchAlgorithmException ex) {
      throw new IllegalStateException(ex);
    }
  }

  @GetMapping("/bookings") public List<Map<String, Object>> mine(@RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "30") int size, Authentication a) {
    int s = Math.min(Math.max(size, 1), 50), p = Math.max(page, 0);
    var rows = db.queryForList("SELECT b.id,b.booking_code,b.status,b.created_at,b.service_address,b.description,b.total_amount,b.payment_status,b.eta_minutes,b.scheduled_at,b.provider_id,b.service_id," +
      "p.business_name,p.avatar_emoji,p.avatar_index,c.name AS category,c.name_hi AS category_hi,c.icon AS category_icon,s.name AS service_name,s.name_hi AS service_name_hi,(SELECT COUNT(*) FROM reviews r WHERE r.booking_id=b.id) AS reviewed " +
      "FROM bookings b JOIN providers p ON p.id=b.provider_id JOIN categories c ON c.id=b.category_id LEFT JOIN services s ON s.id=b.service_id WHERE b.customer_id=? ORDER BY b.created_at DESC LIMIT ? OFFSET ?", me.id(a), s, (long) p * s);
    profiles.addPartnerArtwork(rows,"provider_id","photo_url");
    return rows;
  }

  /**
   * Home-page "Active Booking" cards: the customer's non-terminal bookings, most urgent first (partner arrived, on the way, in progress, accepted, requested).
   * No start code, phone or coordinates here - those stay on the detail endpoint. journeyState tells the client whether the partner has arrived
   * (ARRIVED is a tracking-session state; the booking itself stays ON_THE_WAY until the start code is verified).
   */
  @GetMapping("/bookings/active") public List<Map<String, Object>> active(Authentication a) {
    var rows = db.queryForList("SELECT b.id,b.booking_code,b.status,b.created_at,b.updated_at,b.scheduled_at,b.eta_minutes,b.provider_id,b.total_amount," +
      "CASE WHEN b.status IN ('ACCEPTED','ON_THE_WAY','IN_PROGRESS') THEN pu.phone END AS provider_phone," +
      "p.business_name,p.avatar_emoji,p.avatar_index,c.name AS category,c.name_hi AS category_hi,c.icon AS category_icon,s.name AS service_name,s.name_hi AS service_name_hi," +
      "(SELECT ts.status FROM tracking_sessions ts WHERE ts.booking_id=b.id ORDER BY ts.id DESC LIMIT 1) AS journey_state " +
      "FROM bookings b JOIN providers p ON p.id=b.provider_id JOIN users pu ON pu.id=p.user_id JOIN categories c ON c.id=b.category_id LEFT JOIN services s ON s.id=b.service_id " +
      "WHERE b.customer_id=? AND b.status IN ('REQUESTED','ACCEPTED','ON_THE_WAY','IN_PROGRESS') " +
      "ORDER BY FIELD(b.status,'ON_THE_WAY','IN_PROGRESS','ACCEPTED','REQUESTED'), b.created_at DESC LIMIT 20", me.id(a));
    profiles.addPartnerArtwork(rows, "provider_id", "photo_url");
    return rows;
  }

  /** Tracking screen: details + timeline. The start code is shown only to the customer; the provider phone only after acceptance. */
  @GetMapping("/bookings/{id}") public Map<String, Object> detail(@PathVariable long id, Authentication a) {
    long uid = me.id(a); access(id, uid);
    Map<String, Object> d = new LinkedHashMap<>(bookings.detailFor(id));
    boolean isCustomer = ((Number) d.get("customer_id")).longValue() == uid;
    String status = (String) d.get("status");
    if (!isCustomer) {
      d.remove("start_code"); d.remove("source_address_id");
      // The partner sees the recipient's number, the pin and the instructions only once they have accepted the job (and not after it was refused / cancelled / expired).
      if (!ACTIVE_FOR_PARTNER.contains(status) && !"COMPLETED".equals(status)) { d.remove("contact_phone"); d.remove("partner_instructions"); d.remove("latitude"); d.remove("longitude"); }
    }
    else if (BookingService.TERMINAL.contains(status)) d.remove("start_code");
    if (isCustomer && (status.equals("REQUESTED") || BookingService.TERMINAL.contains(status) && !status.equals("COMPLETED"))) d.remove("provider_phone");
    d.put("timeline", bookings.timeline(id));
    d.put("viewerIsCustomer", isCustomer);
    profiles.addPartnerArtwork(List.of(d),"provider_id","photo_url");
    return d;
  }

  @GetMapping("/bookings/{id}/history") public List<Map<String, Object>> history(@PathVariable long id, Authentication a) {
    access(id, me.id(a)); return bookings.timeline(id);
  }

  @PatchMapping("/bookings/{id}/status") public Map<String, Object> status(@PathVariable long id, @Valid @RequestBody StatusUpdate r, Authentication a) {
    long uid = me.id(a);
    bookings.transition(id, uid, me.actor(a), r.status(), r.reason(), r.startCode(), r.finalAmount());
    return detail(id, a);
  }

  public Map<String,Object> paid(long id, Authentication actor) {
    return paid(id,null,actor);
  }

  @PostMapping("/bookings/{id}/payment-received") public Map<String, Object> paid(@PathVariable long id, @Valid @RequestBody(required=false) PaymentRecord payment, Authentication a) {
    if (payment == null) bookings.markPaid(id, me.id(a));
    else bookings.markPaid(id, me.id(a), payment.method());
    return detail(id, a);
  }

  @GetMapping("/bookings/{id}/messages") public List<Map<String, Object>> messages(@PathVariable long id, Authentication a) {
    long uid = me.id(a); access(id, uid);
    var rows = db.queryForList("""
        SELECT m.id,m.body,m.created_at,m.sender_id,(m.sender_id=?) AS mine,u.full_name AS sender_name,
          (p.user_id=m.sender_id) AS partner_sender,
          CASE WHEN p.user_id=m.sender_id THEN p.avatar_index ELSE NULL END AS avatar_index,
          CASE WHEN p.user_id=m.sender_id THEN p.id ELSE NULL END AS sender_provider_id
        FROM booking_messages m JOIN users u ON u.id=m.sender_id JOIN bookings b ON b.id=m.booking_id
        JOIN providers p ON p.id=b.provider_id WHERE m.booking_id=? ORDER BY m.id DESC LIMIT 100
        """, uid,id);
    profiles.addPartnerArtwork(rows,"sender_provider_id","photo_url");
    rows.forEach(row->row.remove("sender_provider_id"));
    return rows;
  }

  @PostMapping("/bookings/{id}/messages") public Map<String, Object> send(@PathVariable long id, @Valid @RequestBody MessageReq r, Authentication a) {
    long uid = me.id(a); access(id, uid);
    Map<String, Object> b = db.queryForMap("SELECT b.booking_code,b.status,b.customer_id,p.user_id AS provider_user_id FROM bookings b JOIN providers p ON p.id=b.provider_id WHERE b.id=?", id);
    if (BookingService.TERMINAL.contains((String) b.get("status")) && !"COMPLETED".equals(b.get("status"))) throw new IllegalArgumentException("Chat is closed for this booking.");
    long mid = sql.insert("INSERT INTO booking_messages(booking_id,sender_id,body) VALUES(?,?,?)", id, uid, r.body().trim());
    boolean senderIsCustomer = ((Number) b.get("customer_id")).longValue() == uid;
    long other = senderIsCustomer ? ((Number) b.get("provider_user_id")).longValue() : ((Number) b.get("customer_id")).longValue();
    notify.toUser(other, "CHAT_MESSAGE", "New message on " + b.get("booking_code"), r.body().trim(), "BOOKING", id, senderIsCustomer ? "PROVIDER" : "USER", "NORMAL");
    return Map.of("id", mid);
  }

  @Transactional
  @PostMapping("/reviews") public Map<String, Object> review(@Valid @RequestBody ReviewCreate r, Authentication a) {
    long uid = me.id(a);
    var rows = db.queryForList("SELECT b.provider_id,b.booking_code,p.business_name,p.user_id FROM bookings b JOIN providers p ON p.id=b.provider_id WHERE b.id=? AND b.customer_id=? AND b.status='COMPLETED'", r.bookingId(), uid);
    if (rows.isEmpty()) throw new IllegalArgumentException("Only completed bookings can be reviewed");
    long pid = ((Number) rows.get(0).get("provider_id")).longValue();
    ReviewRatings.lock(db,pid);
    long rid = sql.insert("INSERT INTO reviews(booking_id,customer_id,provider_id,rating,comment) VALUES(?,?,?,?,?)", r.bookingId(), uid, pid, r.rating(), r.comment());
    reviewMedia.attach(uid, FeatureMedia.Purpose.REVIEW, rid, r.drafts() == null ? List.of() : r.drafts());
    ReviewRatings.recalculate(db,pid);
    notify.toUser(((Number) rows.get(0).get("user_id")).longValue(), "REVIEW_RECEIVED", "New " + r.rating() + "-star review", "Booking " + rows.get(0).get("booking_code") + ": " + (r.comment() == null ? "" : r.comment()), "BOOKING", r.bookingId(), "PROVIDER", "NORMAL");
    notify.toStaff("REVIEW_RECEIVED", "New review (" + r.rating() + "\u2605)", rows.get(0).get("business_name") + " received a " + r.rating() + "-star review.", "BOOKING", r.bookingId(), "LOW");
    return Map.of("message", "Review saved", "id", rid);
  }

  @PostMapping("/reviews/{id}/reply") public Map<String, Object> reply(@PathVariable long id, @Valid @RequestBody ReplyReq r, Authentication a) {
    int n = db.update("UPDATE reviews r JOIN providers p ON p.id=r.provider_id SET r.provider_response=?, r.responded_at=UTC_TIMESTAMP() WHERE r.id=? AND p.user_id=? AND r.status='PUBLISHED'", r.response().trim(), id, me.id(a));
    if (n == 0) throw new IllegalArgumentException("Review not found");
    return Map.of("message", "Reply posted");
  }

  private void access(long bookingId, long uid) {
    Integer n = db.queryForObject("SELECT COUNT(*) FROM bookings b JOIN providers p ON p.id=b.provider_id WHERE b.id=? AND (b.customer_id=? OR p.user_id=?)", Integer.class, bookingId, uid, uid);
    if (n == null || n == 0) throw new org.springframework.dao.EmptyResultDataAccessException("Booking not found", 1);
  }
}
