package com.narayanix.dialoo.service;

import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import static org.junit.jupiter.api.Assertions.*;

class PhoneTokenPolicyTest {
  private final JwtService jwt=new JwtService("testing-only-a-32-byte-signing-key-for-tests",10);

  @Test void boundTokenMustMatchAccountAndPhoneGeneration() {
    var claims=jwt.parse(jwt.createBound("9876543210","CUSTOMER","CUSTOMER",7,3));
    assertTrue(JwtService.matchesPhoneAccount(claims,Map.of("id",7L,"phone_epoch",3L),null));
    assertFalse(JwtService.matchesPhoneAccount(claims,Map.of("id",7L,"phone_epoch",4L),null));
    assertFalse(JwtService.matchesPhoneAccount(claims,Map.of("id",8L,"phone_epoch",3L),null));
  }

  @Test void oldUnboundTokenCannotAuthorizeAfterNumberReuse() {
    var claims=jwt.parse(jwt.create("+919876543210","CUSTOMER","CUSTOMER"));
    JdbcTemplate db=new JdbcTemplate() {
      @Override public <T> List<T> queryForList(String sql,Class<T> type,Object... args) {
        assertTrue(sql.contains("mobile_token_fences"));
        assertArrayEquals(new Object[]{"9876543210"},args);
        return List.of(type.cast("9876543210"));
      }
    };
    assertFalse(JwtService.matchesPhoneAccount(claims,Map.of("id",8L,"phone_epoch",0L),db));
  }
}
