package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.*;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/admin/providers/{id}/tax-eligibility")
public class PartnerTaxController {
  public record Version(@NotNull Boolean eligible,@NotBlank @Size(max=120) String verificationReference,
      @NotNull LocalDateTime effectiveFrom,LocalDateTime effectiveUntil) {}

  private final JdbcTemplate db;
  private final Sql sql;
  private final CurrentUser user;
  private final PermissionService permission;
  private final AuditService audit;

  public PartnerTaxController(JdbcTemplate db,Sql sql,CurrentUser user,PermissionService permission,AuditService audit) {
    this.db=db; this.sql=sql; this.user=user; this.permission=permission; this.audit=audit;
  }

  @GetMapping
  public List<Map<String,Object>> list(@PathVariable long id,Authentication actor) {
    permission.require(actor,"SETTINGS_MANAGE");
    return db.queryForList("SELECT * FROM partner_tax_eligibility_versions WHERE provider_id=? ORDER BY id DESC LIMIT 50",id);
  }

  @PostMapping
  @Transactional
  public Map<String,Object> record(@PathVariable long id,@Valid @RequestBody Version v,Authentication actor,HttpServletRequest request) {
    permission.require(actor,"SETTINGS_MANAGE");
    if (v.effectiveUntil()!=null && !v.effectiveUntil().isAfter(v.effectiveFrom())) {
      throw new IllegalArgumentException("End time must follow start time.");
    }
    if (db.queryForList("SELECT id FROM providers WHERE id=? AND deleted_at IS NULL",Long.class,id).isEmpty()) {
      throw new IllegalArgumentException("Partner not found.");
    }
    long actorId=user.id(actor);
    long version=sql.insert("""
      INSERT INTO partner_tax_eligibility_versions(provider_id,eligible,verification_reference,effective_from,effective_until,created_by)
      VALUES(?,?,?,?,?,?)
      """,id,v.eligible(),v.verificationReference().trim(),v.effectiveFrom(),v.effectiveUntil(),actorId);
    audit.log(actorId,"PARTNER_TAX_ELIGIBILITY","PROVIDER",Long.toString(id),"Version "+version,request.getRemoteAddr());
    return Map.of("id",version);
  }
}
