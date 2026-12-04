package com.narayanix.dialoo.service;

import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class MobileChangeService {
  private static final Set<String> STAFF=Set.of("ADMIN","SUPER_ADMIN","SUPPORT");
  private final JdbcTemplate db;
  private final OtpService otp;
  private final TokenService tokens;
  private final RequestThrottle requests = new RequestThrottle(3, 600_000);
  private final RequestThrottle attempts = new RequestThrottle(10, 600_000);

  public record Challenge(String id, int expiresInSeconds) {}

  MobileChangeService(JdbcTemplate db, OtpService otp, TokenService tokens) {
    this.db=db;
    this.otp=otp;
    this.tokens=tokens;
  }

  public Challenge request(long user,String mobile,String ip) {
    var account = account(user,false);
    String suppliedOld=(String)account.get("phone");
    String old=OtpService.normalize(suppliedOld);
    String next=OtpService.normalize(mobile);
    if (old.equals(next)) throw new IllegalArgumentException("Enter a different mobile number.");
    requests.check("user:"+user, "Please wait before requesting more mobile change codes.");
    requests.check("destination:"+next, "Please wait before requesting more mobile change codes.");
    available(next);
    String id="MC"+UUID.randomUUID().toString().replace("-","").substring(0,17);
    db.update("INSERT INTO mobile_change_requests(id,user_id,old_phone,new_phone,expires_at) VALUES(?,?,?,?,UTC_TIMESTAMP()+INTERVAL 10 MINUTE)",
        id,user,suppliedOld,next);
    int oldExpiry=otp.request(old,ip,id).expiresInSeconds();
    int nextExpiry=otp.request(next,ip,id).expiresInSeconds();
    return new Challenge(id,Math.min(600,Math.min(oldExpiry,nextExpiry)));
  }

  @Transactional(noRollbackFor=IllegalArgumentException.class)
  public void verify(long user,String challenge,String currentCode,String newCode) {
    attempts.check(Long.toString(user), "Too many mobile change attempts.");
    Map<String,Object> account=account(user,true);
    var requests=db.queryForList("""
        SELECT old_phone,new_phone FROM mobile_change_requests WHERE id=? AND user_id=?
        AND used_at IS NULL AND expires_at>UTC_TIMESTAMP() FOR UPDATE
        """,challenge,user);
    if(requests.isEmpty()) throw new IllegalArgumentException("Mobile change expired. Request new codes.");
    var request=requests.getFirst();
    String old=(String)request.get("old_phone");
    String next=(String)request.get("new_phone");
    if (!old.equals(account.get("phone"))) throw new IllegalArgumentException("Mobile number already changed.");
    available(next);
    String normalizedOld=OtpService.normalize(old);
    // Remember the valid side of this specific challenge so a typo on the other side is recoverable.
    verifySide(normalizedOld, currentCode, challenge);
    verifySide(next,newCode,challenge);
    db.update("INSERT IGNORE INTO mobile_token_fences(mobile) VALUES(?),(?)",normalizedOld,next);
    db.update("UPDATE users SET phone=?,phone_epoch=phone_epoch+1 WHERE id=?",next,user);
    db.update("UPDATE mobile_change_requests SET used_at=UTC_TIMESTAMP() WHERE id=?",challenge);
    tokens.revokeAll(user);
  }

  private void verifySide(String number,String code,String purpose) {
    var verified=db.queryForList("""
        SELECT id FROM otp_verifications WHERE mobile_number=? AND purpose=?
        AND verified_at IS NOT NULL LIMIT 1
        """,Long.class,number,purpose);
    if (verified.isEmpty()) otp.verify(number,code,purpose);
  }

  private Map<String,Object> account(long user,boolean lock) {
    var row=db.queryForMap("SELECT phone,role,enabled FROM users WHERE id=?"+(lock?" FOR UPDATE":""),user);
    if (!Boolean.TRUE.equals(row.get("enabled")) || STAFF.contains(row.get("role"))) {
      throw new ForbiddenException("This account cannot use mobile self-service.");
    }
    return row;
  }

  private void available(String number) {
    if (!db.queryForList("SELECT id FROM users WHERE phone IN (?,?,?,?)",Long.class,
        number,"+91"+number,"91"+number,"0"+number).isEmpty()) {
      throw new IllegalArgumentException("This mobile number cannot be used.");
    }
  }

  @Scheduled(fixedDelay=900_000)
  public void cleanup() {
    db.update("DELETE FROM mobile_change_requests WHERE expires_at<UTC_TIMESTAMP()-INTERVAL 1 DAY LIMIT 1000");
  }
}
