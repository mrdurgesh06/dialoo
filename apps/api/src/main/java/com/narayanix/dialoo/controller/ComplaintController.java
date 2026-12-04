package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.ComplaintService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.PermissionService;
import com.narayanix.dialoo.service.RequestThrottle;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.Map;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class ComplaintController {
  public record NewComplaint(@NotBlank @Pattern(regexp = "SERVICE_QUALITY|PAYMENT|INCOMPLETE_WORK|EXTRA_CHARGES|BEHAVIOUR|DAMAGE|NO_SHOW|CANCELLATION|OTHER") String category,
      @NotBlank @Size(max = 160) String subject, @NotBlank @Size(max = 2000) String description) {}
  public record Evidence(@jakarta.validation.constraints.NotEmpty @Size(max=7) List<String> drafts) {}
  public record Message(@NotBlank @Size(max = 2000) String note, boolean internal) {}
  public record Update(@NotBlank @Pattern(regexp = "OPEN|UNDER_REVIEW|AWAITING_CUSTOMER|AWAITING_PARTNER|RESOLVED|CLOSED|REOPENED") String status,
      @NotBlank @Pattern(regexp = "LOW|NORMAL|HIGH|URGENT") String priority, Long assignedAdminId,
      @Size(max = 2000) String resolution) {}
  private final ComplaintService complaints;
  private final CurrentUser me;
  private final PermissionService permissions;
  private final AuditService audit;
  private final RequestThrottle creation = new RequestThrottle(6, 60L * 60 * 1000);
  private final RequestThrottle messaging = new RequestThrottle(20, 60_000);

  public ComplaintController(ComplaintService complaints, CurrentUser me, PermissionService permissions, AuditService audit) {
    this.complaints = complaints;
    this.me = me;
    this.permissions = permissions;
    this.audit = audit;
  }

  @GetMapping("/bookings/{bookingId}/complaints")
  public ResponseEntity<List<Map<String, Object>>> list(@PathVariable long bookingId, Authentication auth) {
    return privateResponse(complaints.listForBooking(bookingId, me.id(auth), me.actor(auth)));
  }

  @PostMapping("/bookings/{bookingId}/complaints")
  public ResponseEntity<Map<String, Object>> create(@PathVariable long bookingId, @Valid @RequestBody NewComplaint input,
      Authentication auth, HttpServletRequest request) {
    long user = me.id(auth);
    creation.check(Long.toString(user), "Complaint creation limit reached.");
    var result = complaints.create(bookingId, user, me.actor(auth), input.category(), input.subject(), input.description());
    audit.log(user, "COMPLAINT_CREATED", "COMPLAINT", result.get("id").toString(), null, request.getRemoteAddr());
    return privateResponse(result);
  }

  @GetMapping("/complaints/{id}")
  public ResponseEntity<Map<String, Object>> detail(@PathVariable long id, Authentication auth) {
    return privateResponse(complaints.detail(id, me.id(auth), me.actor(auth)));
  }

  @PostMapping("/complaints/{id}/messages")
  public Map<String, Boolean> reply(@PathVariable long id, @Valid @RequestBody Message input, Authentication auth) {
    long user = me.id(auth);
    messaging.check(Long.toString(user), "Complaint message limit reached.");
    complaints.reply(id, user, me.actor(auth), input.note(), input.internal());
    return Map.of("saved", true);
  }

  @PostMapping("/complaints/{id}/evidence")
  public Map<String,Boolean> evidence(@PathVariable long id, @Valid @RequestBody Evidence evidence, Authentication auth,
      HttpServletRequest request) {
    long user = me.id(auth);
    complaints.attachEvidence(id, user, me.actor(auth), evidence.drafts());
    audit.log(user,"COMPLAINT_EVIDENCE_ADDED","COMPLAINT",Long.toString(id),null,request.getRemoteAddr());
    return Map.of("saved",true);
  }

  @GetMapping("/admin/complaints")
  public ResponseEntity<List<Map<String, Object>>> adminList(@RequestParam(required = false) String status,
      @RequestParam(required = false) String q, @RequestParam(defaultValue = "0") int page, Authentication auth) {
    permissions.require(auth, "BOOKING_VIEW");
    return privateResponse(complaints.adminList(status, q, page));
  }

  @GetMapping("/admin/complaints/{id}")
  public ResponseEntity<Map<String, Object>> adminDetail(@PathVariable long id, Authentication auth) {
    permissions.require(auth, "BOOKING_VIEW");
    return privateResponse(complaints.detail(id, null, "STAFF"));
  }

  @PutMapping("/admin/complaints/{id}")
  public Map<String, Boolean> adminUpdate(@PathVariable long id, @Valid @RequestBody Update input, Authentication auth,
      HttpServletRequest request) {
    permissions.require(auth, "BOOKING_MANAGE");
    long staff = me.id(auth);
    complaints.update(id, staff, input.status(), input.priority(), input.assignedAdminId(), input.resolution());
    audit.log(staff, "COMPLAINT_UPDATED", "COMPLAINT", String.valueOf(id), input.status(), request.getRemoteAddr());
    return Map.of("saved", true);
  }

  @PostMapping("/admin/complaints/{id}/messages")
  public Map<String, Boolean> adminReply(@PathVariable long id, @Valid @RequestBody Message input, Authentication auth,
      HttpServletRequest request) {
    permissions.require(auth, "BOOKING_MANAGE");
    long staff = me.id(auth);
    messaging.check(Long.toString(staff), "Complaint message limit reached.");
    complaints.reply(id, staff, "STAFF", input.note(), input.internal());
    audit.log(staff, input.internal() ? "COMPLAINT_INTERNAL_NOTE" : "COMPLAINT_REPLY",
        "COMPLAINT", String.valueOf(id), null, request.getRemoteAddr());
    return Map.of("saved", true);
  }

  private static <T> ResponseEntity<T> privateResponse(T data) {
    return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(data);
  }
}
