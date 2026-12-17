package com.narayanix.dialoo.tracking;

import com.narayanix.dialoo.service.AuditService;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.messaging.MessageDeliveryException;
import org.springframework.messaging.simp.stomp.StompCommand;
import org.springframework.messaging.simp.stomp.StompHeaderAccessor;
import org.springframework.messaging.support.MessageBuilder;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class StompSubscriptionTest {
  @Test void bookingSubscriptionRequiresMatchingOwnerAndRole() {
    var database = mock(JdbcTemplate.class);
    when(database.queryForList(anyString(), eq(15L))).thenReturn(List.of(Map.of("customer_id", 10L, "puid", 20L)));
    var interceptor = new StompAuthInterceptor(null, database, mock(AuditService.class));
    assertThrows(MessageDeliveryException.class, () -> subscribe(interceptor, 10L, "PROVIDER", Long.MAX_VALUE));
    assertThrows(MessageDeliveryException.class, () -> subscribe(interceptor, 11L, "CUSTOMER", Long.MAX_VALUE));
    assertThrows(MessageDeliveryException.class, () -> subscribe(interceptor, 10L, "CUSTOMER", 0));
    assertDoesNotThrow(() -> subscribe(interceptor, 10L, "CUSTOMER", Long.MAX_VALUE));
    assertDoesNotThrow(() -> subscribe(interceptor, 20L, "PROVIDER", Long.MAX_VALUE));
  }

  private static void subscribe(StompAuthInterceptor interceptor, long id, String actor, long expires) {
    var headers = StompHeaderAccessor.create(StompCommand.SUBSCRIBE);
    headers.setDestination("/topic/bookings/15/tracking");
    headers.setUser(new WsUser("fixture", id, "CUSTOMER", actor, expires));
    interceptor.preSend(MessageBuilder.createMessage(new byte[0], headers.getMessageHeaders()), null);
  }
}
