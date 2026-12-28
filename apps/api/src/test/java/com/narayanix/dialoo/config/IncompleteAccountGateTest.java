package com.narayanix.dialoo.config;

import com.narayanix.dialoo.service.PasswordPolicy;
import java.util.List;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;

import static org.junit.jupiter.api.Assertions.*;

class IncompleteAccountGateTest {
  @AfterEach void clear() { SecurityContextHolder.clearContext(); }

  private static void signIn(boolean incomplete) {
    var authorities = new java.util.ArrayList<>(List.of(new SimpleGrantedAuthority("ROLE_CUSTOMER"), new SimpleGrantedAuthority("ACTOR_CUSTOMER")));
    if (incomplete) authorities.add(new SimpleGrantedAuthority(SecurityConfig.INCOMPLETE_AUTHORITY));
    SecurityContextHolder.getContext().setAuthentication(new UsernamePasswordAuthenticationToken("9876543210", null, authorities));
  }

  private static boolean blocked(String path) { return SecurityConfig.blockedForIncompleteAccount(new MockHttpServletRequest("POST", path)); }

  @Test
  void incompleteAccountsMayOnlyCompleteTheirProfile() {
    signIn(true);
    assertFalse(blocked("/api/v1/auth/me"));
    assertFalse(blocked("/api/v1/auth/complete-profile"));
    assertFalse(blocked("/api/v1/auth/logout"));
    assertTrue(blocked("/api/v1/bookings"));
    assertTrue(blocked("/api/v1/checkout/preview"));
    assertTrue(blocked("/api/v1/providers/apply"));
    assertTrue(blocked("/api/v1/provider/me"));
    assertTrue(blocked("/api/v1/profile/mobile-change/request"));
  }

  @Test
  void completeAndAnonymousRequestsAreNotAffected() {
    assertFalse(blocked("/api/v1/bookings"));
    signIn(false);
    assertFalse(blocked("/api/v1/bookings"));
  }

  @Test
  void accountPasswordRules() {
    assertDoesNotThrow(() -> PasswordPolicy.checkAccount("Sunrise42", "9876543210"));
    assertThrows(IllegalArgumentException.class, () -> PasswordPolicy.checkAccount("Sun42", null));
    assertThrows(IllegalArgumentException.class, () -> PasswordPolicy.checkAccount("sunrisesunrise", null));
    assertThrows(IllegalArgumentException.class, () -> PasswordPolicy.checkAccount("12345678901", null));
    assertThrows(IllegalArgumentException.class, () -> PasswordPolicy.checkAccount("Password123", null));
    assertThrows(IllegalArgumentException.class, () -> PasswordPolicy.checkAccount("a9876543210", "9876543210"));
    assertThrows(IllegalArgumentException.class, () -> PasswordPolicy.checkAccount(" Sunrise42", null));
    assertThrows(IllegalArgumentException.class, () -> PasswordPolicy.checkAccount("a1".repeat(37), null));
  }
}
