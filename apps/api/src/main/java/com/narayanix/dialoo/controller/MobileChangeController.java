package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.MobileChangeService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.Map;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/profile/mobile-change")
public class MobileChangeController {
  public record Request(@NotBlank @Size(max=24) String mobile) {}
  public record Verify(@NotBlank @Pattern(regexp="MC[0-9a-f]{17}") String challenge,
      @NotBlank @Pattern(regexp="[0-9]{6}") String currentCode,
      @NotBlank @Pattern(regexp="[0-9]{6}") String newCode) {}
  private final MobileChangeService changes;
  private final CurrentUser me;
  private final AuditService audit;

  public MobileChangeController(MobileChangeService changes,CurrentUser me,AuditService audit) {
    this.changes=changes;
    this.me=me;
    this.audit=audit;
  }

  @PostMapping("/request")
  public MobileChangeService.Challenge request(@Valid @RequestBody Request input,Authentication auth,HttpServletRequest request) {
    return changes.request(me.id(auth),input.mobile(),request.getRemoteAddr());
  }

  @PostMapping("/verify")
  public Map<String,Boolean> verify(@Valid @RequestBody Verify input,Authentication auth,HttpServletRequest request) {
    long user=me.id(auth);
    changes.verify(user,input.challenge(),input.currentCode(),input.newCode());
    audit.log(user,"MOBILE_CHANGED","USER",Long.toString(user),null,request.getRemoteAddr());
    return Map.of("changed",true);
  }
}
