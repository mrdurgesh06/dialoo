package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.PermissionService;
import com.narayanix.dialoo.service.Sql;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** Planning only. No configuration version can activate paid billing in this release. */
@RestController
@RequestMapping("/api/v1/admin/revenue-configuration")
public class RevenueConfigurationController {
  public record Proposal(@NotNull @Pattern(regexp="FREE|SUBSCRIPTION_ONLY|HYBRID") String mode,
      @NotNull @Pattern(regexp="MONTHLY|QUARTERLY|ANNUAL") String cadence,
      @NotNull @Min(1) @Max(366) Integer validityDays,
      @NotNull @Min(0) @Max(90) Integer graceDays,
      boolean renewalEnabled,@NotNull @Min(0) @Max(90) Integer reminderDays,
      @NotNull @DecimalMin("0") @DecimalMax("100") @Digits(integer=3,fraction=2) BigDecimal commission,
      @NotNull @DecimalMin("0") @DecimalMax("100") @Digits(integer=3,fraction=2) BigDecimal premiumReduction,
      LocalDateTime proposedEffectiveFrom) {}

  private final JdbcTemplate db;
  private final Sql sql;
  private final PermissionService permissions;
  private final CurrentUser me;
  private final AuditService audit;

  public RevenueConfigurationController(JdbcTemplate db,Sql sql,PermissionService permissions,CurrentUser me,AuditService audit) {
    this.db=db;
    this.sql=sql;
    this.permissions=permissions;
    this.me=me;
    this.audit=audit;
  }

  @GetMapping
  public Map<String,Object> view(Authentication actor) {
    permissions.require(actor,"SETTINGS_MANAGE");
    return Map.of("activeMode","FREE","gatewayReady",false,"draftHistory",db.queryForList(
        "SELECT * FROM revenue_configuration_versions ORDER BY id DESC LIMIT 50"));
  }

  @GetMapping("/usage")
  public Map<String,Object> evidenceUsage(Authentication actor) {
    permissions.require(actor,"SETTINGS_MANAGE");
    return Map.of("evidence",db.queryForList("""
      SELECT p.purpose,COUNT(m.id) AS assets,COALESCE(SUM(m.size_bytes),0) AS original_bytes,
        SUM(CASE WHEN m.retention_hold THEN 1 ELSE 0 END) AS held_assets,
        SUM(CASE WHEN m.quotation_id IS NOT NULL OR m.additional_work_id IS NOT NULL THEN 1 ELSE 0 END) AS attached_assets,
        SUM(CASE WHEN m.expires_at<=UTC_TIMESTAMP() AND NOT m.retention_hold
          AND m.quotation_id IS NULL AND m.additional_work_id IS NULL AND m.complaint_id IS NULL
          AND m.portfolio_id IS NULL AND m.review_id IS NULL
          AND NOT EXISTS (SELECT 1 FROM booking_complaints c WHERE c.booking_id=m.draft_booking_id AND c.status<>'CLOSED')
          THEN 1 ELSE 0 END) AS pending_cleanup,
        SUM(CASE WHEN m.cleanup_retry_at>UTC_TIMESTAMP() THEN 1 ELSE 0 END) AS deferred_assets,
        COALESCE(t.deleted_assets,0) AS deleted_assets,COALESCE(t.deleted_original_bytes,0) AS deleted_original_bytes
      FROM (SELECT 'QUOTATION' purpose UNION ALL SELECT 'ADDITIONAL_WORK') p
      LEFT JOIN feature_media m ON m.purpose=p.purpose
      LEFT JOIN feature_media_cleanup_totals t ON t.purpose=p.purpose
      GROUP BY p.purpose,t.deleted_assets,t.deleted_original_bytes
      """));
  }

  @PostMapping
  @Transactional
  public Map<String,Object> save(@Valid @RequestBody Proposal p,Authentication actor,HttpServletRequest request) {
    permissions.require(actor,"SETTINGS_MANAGE");
    if (p.premiumReduction().compareTo(p.commission())>0 || p.reminderDays()>p.validityDays() ||
        (!"HYBRID".equals(p.mode()) && p.commission().signum()>0)) {
      throw new IllegalArgumentException("Incompatible commission, premium reduction, or reminder settings.");
    }
    db.queryForObject("SELECT id FROM revenue_schedule_lock WHERE id=1 FOR UPDATE", Integer.class);
    LocalDateTime start = p.proposedEffectiveFrom();
    if (start != null) {
      start = start.truncatedTo(java.time.temporal.ChronoUnit.SECONDS);
      LocalDateTime now = db.queryForObject("SELECT UTC_TIMESTAMP()", LocalDateTime.class);
      if (!start.isAfter(now)) throw new IllegalArgumentException("Proposed effective time must be in the future (UTC).");
      LocalDateTime end = start.plusDays(p.validityDays() + p.graceDays());
      if (!db.queryForList("""
          SELECT id FROM revenue_configuration_versions
          WHERE cadence=? AND proposed_effective_from < ?
            AND TIMESTAMPADD(DAY, validity_days + grace_days, proposed_effective_from) > ?
          LIMIT 1 FOR UPDATE
          """, p.cadence(), end, start).isEmpty()) {
        throw new org.springframework.web.server.ResponseStatusException(
            org.springframework.http.HttpStatus.CONFLICT, "An inactive plan already covers part of this period.");
      }
    } else if (!db.queryForList("""
        SELECT id FROM revenue_configuration_versions WHERE proposed_effective_from IS NULL
          AND mode=? AND cadence=? AND validity_days=? AND grace_days=? AND renewal_enabled=?
          AND reminder_days=? AND commission_percent=? AND premium_reduction_points=? LIMIT 1 FOR UPDATE
        """, p.mode(), p.cadence(), p.validityDays(), p.graceDays(), p.renewalEnabled(), p.reminderDays(),
        p.commission(), p.premiumReduction()).isEmpty()) {
      throw new org.springframework.web.server.ResponseStatusException(
          org.springframework.http.HttpStatus.CONFLICT, "This inactive draft already exists.");
    }
    long actorId=me.id(actor);
    long id=sql.insert("""
      INSERT INTO revenue_configuration_versions(mode,cadence,validity_days,grace_days,renewal_enabled,
        reminder_days,commission_percent,premium_reduction_points,proposed_effective_from,created_by)
      VALUES(?,?,?,?,?,?,?,?,?,?)
      """,p.mode(),p.cadence(),p.validityDays(),p.graceDays(),p.renewalEnabled(),p.reminderDays(),
      p.commission(),p.premiumReduction(),start,actorId);
    audit.log(actorId,"REVENUE_DRAFT_SAVED","REVENUE_CONFIGURATION",Long.toString(id),p.mode(),request.getRemoteAddr());
    return Map.of("id",id,"status","DRAFT","activeMode","FREE");
  }
}
