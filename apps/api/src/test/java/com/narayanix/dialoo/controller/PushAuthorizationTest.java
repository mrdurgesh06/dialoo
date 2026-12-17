package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.CurrentUser;
import com.narayanix.dialoo.service.ForbiddenException;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

class PushAuthorizationTest {
  private final JdbcTemplate db = mock(JdbcTemplate.class);
  private final CurrentUser me = mock(CurrentUser.class);
  private final Authentication actor = mock(Authentication.class);

  @Test void notificationDetailRequiresRecipientAndRoleAudience() {
    when(me.id(actor)).thenReturn(27L);
    when(me.actor(actor)).thenReturn("PROVIDER");
    var controller = new NotificationController(db, me, null);
    var owned = Map.<String, Object>of("id", 41L, "title", "Booking updated");
    when(db.queryForList(contains("audience IN ('PROVIDER','BROADCAST')"), eq(41L), eq(27L)))
        .thenReturn(List.of(owned));

    assertEquals(owned, controller.detail(41L, actor));
    when(db.queryForList(contains("audience IN ('PROVIDER','BROADCAST')"), eq(42L), eq(27L)))
        .thenReturn(List.of());
    assertThrows(ForbiddenException.class, () -> controller.detail(42L, actor));
  }

  @Test void staleRoleCannotRemoveCurrentRoleDeviceAssociation() {
    when(me.id(actor)).thenReturn(27L);
    when(me.actor(actor)).thenReturn("CUSTOMER");

    assertEquals(Map.of("removed", false), new DeviceController(db, me)
        .remove(new DeviceController.TokenRemove("fixture-token"), actor));
    verify(db).update("DELETE FROM device_tokens WHERE token=? AND user_id=? AND actor=? AND installation_hash IS NULL",
        "fixture-token", 27L, "CUSTOMER");
  }
}
