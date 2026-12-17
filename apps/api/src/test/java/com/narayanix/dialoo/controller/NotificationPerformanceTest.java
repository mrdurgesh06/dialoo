package com.narayanix.dialoo.controller;
import com.narayanix.dialoo.service.CurrentUser;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import java.util.Map;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
class NotificationPerformanceTest {
  @Test void customerAndPartnerAndStaffKeepAudienceAndUseOneStatement() {
    for (String actor : new String[]{"CUSTOMER", "PROVIDER", "STAFF"}) {
      var db = mock(JdbcTemplate.class);
      var me = mock(CurrentUser.class);
      var auth = mock(Authentication.class);
      when(me.id(auth)).thenReturn(42L);
      when(me.actor(auth)).thenReturn(actor);
      when(me.isStaff(auth)).thenReturn(actor.equals("STAFF"));
      String suffix = actor.equals("STAFF") ? "" : actor.equals("PROVIDER") ? " AND audience IN ('PROVIDER','BROADCAST')" : " AND audience IN ('USER','BROADCAST')";
      String sql = "SELECT (SELECT COUNT(*) FROM notifications WHERE user_id=? AND read_at IS NULL" + suffix
          + ") AS unread, COALESCE((SELECT id FROM notifications WHERE user_id=?" + suffix
          + " ORDER BY id DESC LIMIT 1),0) AS latestId";
      when(db.queryForMap(sql,42L,42L)).thenReturn(Map.of("unread",2L,"latestId",9L));
      assertEquals(Map.of("unread",2L,"latestId",9L),new NotificationController(db,me,null).unread(auth));
      verify(db).queryForMap(sql,42L,42L);
      verifyNoMoreInteractions(db);
      reset(db);
      when(db.queryForMap(sql,42L,42L)).thenReturn(Map.of("unread",0L,"latestId",0L));
      assertEquals(Map.of("unread",0L,"latestId",0L),new NotificationController(db,me,null).unread(auth));
      verify(db).queryForMap(sql,42L,42L);
      verifyNoMoreInteractions(db);
    }
  }
}
