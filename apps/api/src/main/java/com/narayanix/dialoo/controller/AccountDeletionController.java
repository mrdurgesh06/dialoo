package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.AccountDeletionService;
import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.ForbiddenException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import java.util.Map;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

/** Signed-in users delete their own Dialoo account. The body must say "DELETE" so it cannot happen by accident. */
@RestController
@RequestMapping("/api/v1/profile/delete-account")
public class AccountDeletionController {
  public record Confirm(@NotBlank @Pattern(regexp = "DELETE", message = "Type DELETE to confirm.") String confirm) {}

  private final AccountDeletionService deletion;
  private final CurrentUser me;
  private final AuditService audit;

  public AccountDeletionController(AccountDeletionService deletion, CurrentUser me, AuditService audit) {
    this.deletion = deletion;
    this.me = me;
    this.audit = audit;
  }

  @PostMapping
  public Map<String, Boolean> delete(@Valid @RequestBody Confirm input, Authentication auth, HttpServletRequest request) {
    if (me.isStaff(auth)) throw new ForbiddenException("Staff accounts cannot be deleted from the app.");
    long user = me.id(auth);
    deletion.delete(user);
    audit.log(user, "ACCOUNT_DELETED", "USER", Long.toString(user), null, request.getRemoteAddr());
    return Map.of("deleted", true);
  }
}
