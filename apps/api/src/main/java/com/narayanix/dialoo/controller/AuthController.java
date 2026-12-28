package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.AuthAccounts;
import com.narayanix.dialoo.service.AuthFlowException;
import com.narayanix.dialoo.service.Msg91WidgetVerifier;
import com.narayanix.dialoo.service.OtpService;
import com.narayanix.dialoo.service.PasswordPolicy;
import com.narayanix.dialoo.service.PasswordResetService;
import com.narayanix.dialoo.service.RegistrationService;
import com.narayanix.dialoo.service.TokenService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.HashMap;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.web.bind.annotation.*;

/**
 * Customer and Partner authentication.
 * <ul>
 *   <li>Create Account: /register/start -> REGISTRATION OTP -> /register/verify. No account exists before the OTP.</li>
 *   <li>Log in: mobile (or email) + password, or mobile + LOGIN OTP. Sign-in never creates an account.</li>
 *   <li>Forgot password: PASSWORD_RESET OTP -> new password; every session of the account is revoked.</li>
 * </ul>
 * OTP purposes are separate: a code issued for one purpose is never accepted for another (OtpService hashes the
 * purpose into the code and looks codes up by purpose; MSG91 widget tokens are single use across all flows).
 */
@RestController @RequestMapping("/api/v1/auth")
public class AuthController {
 /** Version of the Terms of Use / Partner Terms / Privacy Policy shown in the app (keep in sync with web TERMS_VERSION). */
 public static final String TERMS_VERSION="2026-11-25";
 /** A login session belongs to exactly one side of Dialoo: a Consumer (CUSTOMER) or a Dialoo Partner (PROVIDER). */
 static String actorOf(String requested){ return "PROVIDER".equalsIgnoreCase(requested==null?"":requested.trim())?"PROVIDER":"CUSTOMER"; }
 private void recordTerms(String phone,Boolean accepted){ if(Boolean.TRUE.equals(accepted)) db.update("UPDATE users SET terms_version=?,terms_accepted_at=UTC_TIMESTAMP() WHERE phone=?",TERMS_VERSION,phone); }
 private final JdbcTemplate db; private final PasswordEncoder encoder; private final TokenService tokens; private final OtpService otp; private final AuditService audit; private final Msg91WidgetVerifier widget; private final PasswordResetService passwordReset; private final AuthAccounts accounts; private final RegistrationService registration;
 public AuthController(JdbcTemplate db,PasswordEncoder encoder,TokenService tokens,OtpService otp,AuditService audit,Msg91WidgetVerifier widget,PasswordResetService passwordReset,AuthAccounts accounts,RegistrationService registration){this.db=db;this.encoder=encoder;this.tokens=tokens;this.otp=otp;this.audit=audit;this.widget=widget;this.passwordReset=passwordReset;this.accounts=accounts;this.registration=registration;}
 public record WidgetPasswordReset(@NotBlank @Size(max=4000) String accessToken,@NotBlank @Size(min=8,max=72) String newPassword){}
 public record Login(@NotBlank String phone,@NotBlank String password,String actor,Boolean acceptedTerms){}
 public record ForgotRequest(@NotBlank String mobile){}
 public record PasswordReset(@NotBlank String mobile,@NotBlank @Pattern(regexp="[0-9]{6}") String otp,@NotBlank @Size(min=8,max=72) String newPassword){}
 public record OtpRequest(@NotBlank String mobile,String purpose){}
 public record OtpVerify(@NotBlank String mobile,@NotBlank @Pattern(regexp="[0-9]{6}") String otp,String actor,Boolean acceptedTerms){}
 public record WidgetVerify(@NotBlank @Size(max=4000) String accessToken,String actor,Boolean acceptedTerms){}
 public record RefreshRequest(@NotBlank String refreshToken){}
 public record ProfileUpdate(@Size(min=2,max=120) String fullName,@Size(max=190) @jakarta.validation.constraints.Email String email,@Pattern(regexp="en|hi") String preferredLanguage){}
 public record RegisterStart(@Size(max=120) String fullName,@NotBlank @Size(max=20) String mobile,@Size(max=190) String email,@NotBlank @Size(max=200) String password,@Size(max=200) String confirmPassword,Boolean acceptedTerms,String actor){}
 public record RegisterRef(@NotBlank @Size(max=64) String registrationId){}
 public record RegisterVerify(@NotBlank @Size(max=64) String registrationId,@Pattern(regexp="[0-9]{6}") String otp,@Size(max=4000) String accessToken){}
 public record CompleteProfile(@Size(max=120) String fullName,@Size(max=190) String email,@Size(max=200) String password,@Size(max=200) String confirmPassword){}

 // ---- Create Account (verified) ----
 /** Old app versions registered without any OTP. That path is closed: no account is created before its mobile is verified. */
 @PostMapping("/register") public Map<String,Object> register(@RequestBody(required=false) Map<String,Object> ignored){
   throw new AuthFlowException(400,"APP_UPDATE_REQUIRED","New accounts now need a verified mobile number. Please update the Dialoo app or create your account at dialoo.in.");
 }
 @PostMapping("/register/start") public Map<String,Object> registerStart(@Valid @RequestBody RegisterStart r,HttpServletRequest req){
   return registration.start(new RegistrationService.Start(r.fullName(),r.mobile(),r.email(),r.password(),r.confirmPassword(),r.acceptedTerms(),r.actor()),req.getRemoteAddr(),widget.anyEnabled());
 }
 @PostMapping("/register/resend") public Map<String,Object> registerResend(@Valid @RequestBody RegisterRef r,HttpServletRequest req){
   return registration.resend(r.registrationId(),req.getRemoteAddr(),widget.anyEnabled());
 }
 @PostMapping("/register/status") public Map<String,Object> registerStatus(@Valid @RequestBody RegisterRef r){ return registration.status(r.registrationId()); }
 @PostMapping("/register/verify") public Map<String,Object> registerVerify(@Valid @RequestBody RegisterVerify r,HttpServletRequest req){
   if((r.otp()==null||r.otp().isBlank())&&(r.accessToken()==null||r.accessToken().isBlank())) throw new IllegalArgumentException("Enter the 6-digit OTP");
   if(r.accessToken()!=null&&!r.accessToken().isBlank()&&!widget.anyEnabled()) throw new IllegalArgumentException("OTP widget is not enabled");
   return registration.verify(r.registrationId(),r.otp(),r.accessToken(),req);
 }

 // ---- Log in with password ----
 @PostMapping("/login") public Map<String,Object> login(@Valid @RequestBody Login l,HttpServletRequest req){
   String identifier=l.phone().trim();
   String asMobile=null; try { asMobile=OtpService.normalize(identifier); } catch(IllegalArgumentException notAMobile) { /* email or legacy format */ }
   var rows=db.queryForList("""
       SELECT full_name,phone,password_hash,role,enabled FROM users
       WHERE phone=? OR phone=? OR LOWER(email)=LOWER(?) ORDER BY CASE WHEN phone=? OR phone=? THEN 0 ELSE 1 END LIMIT 1
       """,identifier,asMobile==null?identifier:asMobile,identifier,identifier,asMobile==null?identifier:asMobile);
   if(rows.isEmpty()||rows.get(0).get("password_hash")==null||!encoder.matches(l.password(),(String)rows.get(0).get("password_hash"))) throw new IllegalArgumentException("Invalid phone or password");
   // Only someone who knows the password learns that the account is disabled.
   if(!Boolean.TRUE.equals(rows.get(0).get("enabled"))) throw AuthFlowException.disabled();
   rejectStaff((String)rows.get(0).get("role"));
   String phone=(String)rows.get(0).get("phone");
   db.update("UPDATE users SET last_login_at=UTC_TIMESTAMP() WHERE phone=?",phone);
   recordTerms(phone,l.acceptedTerms());
   return accounts.signIn(phone,actorOf(l.actor()),req);
 }

 // ---- Log in with OTP (registered numbers only) ----
 /** Tells the client how to run OTP: local (server SMS) or msg91-widget (client widget + server token check).
  * ?platform=mobile returns the MOBILE widget (MSG91_MOBILE_*); anything else (the website sends nothing) returns the WEB widget (MSG91_WEB_*). */
 @GetMapping("/otp/config") public Map<String,Object> otpConfig(@RequestParam(required=false) String platform){
   Msg91WidgetVerifier.Platform p=Msg91WidgetVerifier.Platform.of(platform);
   if(!widget.enabled(p)) return Map.of("mode","local","platform",p.wire());
   return Map.of("mode","msg91-widget","platform",p.wire(),"widgetId",widget.widgetId(p),"tokenAuth",widget.tokenAuth(p));
 }
 /**
  * Starts an OTP sign-in. Unregistered numbers get NOT_REGISTERED (go to Create Account) and no code is sent;
  * disabled accounts get ACCOUNT_DISABLED. In widget mode nothing is sent here: the reply tells the client to send
  * the code with its MSG91 widget (older clients skip this call in widget mode, and /otp/widget-verify still
  * refuses unregistered numbers).
  */
 @PostMapping("/otp/request") public Map<String,Object> otpRequest(@Valid @RequestBody OtpRequest r,HttpServletRequest req){
   if(r.purpose()!=null&&!r.purpose().isBlank()&&!"LOGIN".equalsIgnoreCase(r.purpose().trim()))
     throw new IllegalArgumentException("Use Create Account or Forgot password for this code.");
   String mobile=OtpService.normalize(r.mobile());
   otp.guardLookup(req.getRemoteAddr());
   var account=accounts.requireSignInAccount(mobile);
   Map<String,Object> out=new HashMap<>(); out.put("needsCompletion",account.incomplete());
   if(widget.anyEnabled()){ out.put("message","Continue with the OTP widget"); out.put("otpMode","msg91-widget"); out.put("expiresInSeconds",300); out.put("resendInSeconds",30); return out; }
   var issued=otp.request(mobile,req.getRemoteAddr(),"LOGIN");
   out.put("message","OTP sent"); out.put("otpMode","local"); out.put("expiresInSeconds",issued.expiresInSeconds()); out.put("resendInSeconds",issued.resendInSeconds());
   if(issued.devOtp()!=null) out.put("devOtp",issued.devOtp()); // only when app.otp.dev-mode=true
   return out;
 }
 @PostMapping("/otp/verify") public Map<String,Object> otpVerify(@Valid @RequestBody OtpVerify r,HttpServletRequest req){
   if(widget.anyEnabled()) throw new IllegalArgumentException("Please use the OTP widget to sign in");
   String mobile=OtpService.normalize(r.mobile());
   accounts.requireSignInAccount(mobile); // never verify (or create) for a number with no account
   return completeOtpLogin(otp.verify(mobile,r.otp(),"LOGIN"),r.actor(),r.acceptedTerms(),req);
 }
 @PostMapping("/otp/widget-verify") public Map<String,Object> otpWidgetVerify(@Valid @RequestBody WidgetVerify r,HttpServletRequest req){
   if(!widget.anyEnabled()) throw new IllegalArgumentException("OTP widget login is not enabled");
   return completeOtpLogin(widget.verify(r.accessToken(),"LOGIN"),r.actor(),r.acceptedTerms(),req);
 }
 private Map<String,Object> completeOtpLogin(String mobile,String actor,Boolean acceptedTerms,HttpServletRequest req){
   var account=accounts.requireSignInAccount(mobile);
   String phone=account.phone();
   db.update("UPDATE users SET last_login_at=UTC_TIMESTAMP(), phone_verified_at=COALESCE(phone_verified_at,UTC_TIMESTAMP()) WHERE id=?",account.id());
   recordTerms(phone,acceptedTerms);
   Map<String,Object> out=new HashMap<>(accounts.signIn(phone,actorOf(actor),req)); out.put("isNewUser",false);
   audit.log(account.id(),"AUTH_OTP_LOGIN","USER",String.valueOf(account.id()),null,req.getRemoteAddr());
   return out;
 }

 // ---- Complete a legacy account (name + password) after the mobile was verified by sign-in ----
 @PostMapping("/complete-profile") public Map<String,Object> completeProfile(@Valid @RequestBody CompleteProfile p,org.springframework.security.core.Authentication a,HttpServletRequest req){
   var account=accounts.byPhone(a.getName());
   String name=RegistrationService.cleanName(p.fullName());
   String email=RegistrationService.cleanEmail(p.email());
   if(email!=null&&!db.queryForList("SELECT id FROM users WHERE LOWER(email)=? AND id<>?",email,account.id()).isEmpty())
     throw new AuthFlowException(409,"EMAIL_TAKEN","This email address is already used by another account.");
   String hash=null;
   if(!account.hasPassword()||(p.password()!=null&&!p.password().isEmpty())){
     if(p.password()==null||!p.password().equals(p.confirmPassword())) throw new IllegalArgumentException(account.hasPassword()?"Passwords do not match.":"Choose a password and confirm it.");
     String mobile; try { mobile=OtpService.normalize(account.phone()); } catch(IllegalArgumentException legacyFormat) { mobile=null; }
     PasswordPolicy.checkAccount(p.password(),mobile);
     hash=encoder.encode(p.password());
   }
   db.update("""
       UPDATE users SET full_name=?, email=COALESCE(?,email), password_hash=COALESCE(?,password_hash),
         password_changed_at=CASE WHEN ? IS NULL THEN password_changed_at ELSE UTC_TIMESTAMP() END,
         registration_status='COMPLETE', profile_completed_at=UTC_TIMESTAMP(), phone_verified_at=COALESCE(phone_verified_at,UTC_TIMESTAMP())
       WHERE id=?
       """,name,email,hash,hash,account.id());
   audit.log(account.id(),"AUTH_PROFILE_COMPLETED","USER",String.valueOf(account.id()),null,req.getRemoteAddr());
   return me(a);
 }

 // ---- Forgot password ----
 /** Same reply whether or not the number has an active account; a reset code is only sent when it does. */
 @PostMapping("/password/forgot/request") public Map<String,Object> forgotRequest(@Valid @RequestBody ForgotRequest r,HttpServletRequest req){
   String mobile=OtpService.normalize(r.mobile());
   otp.guardLookup(req.getRemoteAddr());
   var account=accounts.byMobile(mobile);
   Map<String,Object> out=new HashMap<>(); out.put("message","If the account is eligible, a reset code has been issued.");
   if(account.isPresent()&&account.get().enabled()&&!account.get().staff()){
     var issued=otp.request(mobile,req.getRemoteAddr(),"PASSWORD_RESET");
     out.put("expiresInSeconds",issued.expiresInSeconds()); out.put("resendInSeconds",issued.resendInSeconds());
     if(issued.devOtp()!=null) out.put("devOtp",issued.devOtp());
   } else { out.put("expiresInSeconds",300); out.put("resendInSeconds",30); }
   return out;
 }
 @PostMapping("/password/forgot/reset") public Map<String,Object> forgotReset(@Valid @RequestBody PasswordReset r,HttpServletRequest req){
   String mobile=OtpService.normalize(r.mobile());
   PasswordPolicy.checkAccount(r.newPassword(),mobile);
   long userId=passwordReset.resetForVerifiedMobile(otp.verify(mobile,r.otp(),"PASSWORD_RESET"),r.newPassword());
   audit.log(userId,"AUTH_PASSWORD_RESET","USER",String.valueOf(userId),null,req.getRemoteAddr());
   return Map.of("message","Password reset successfully. Please sign in again.");
 }
 /** Password reset after the MSG91 OTP widget verified the mobile. The number comes from MSG91's own token check, never from the client. */
 @PostMapping("/password/forgot/widget-reset") public Map<String,Object> forgotWidgetReset(@Valid @RequestBody WidgetPasswordReset r,HttpServletRequest req){
   if(!widget.anyEnabled()) throw new IllegalArgumentException("OTP widget is not enabled");
   PasswordPolicy.checkAccount(r.newPassword(),null);
   String mobile=widget.verify(r.accessToken(),"PASSWORD_RESET");
   PasswordPolicy.checkAccount(r.newPassword(),mobile);
   long userId=passwordReset.resetForVerifiedMobile(mobile,r.newPassword());
   audit.log(userId,"AUTH_PASSWORD_RESET","USER",String.valueOf(userId),null,req.getRemoteAddr());
   return Map.of("message","Password reset successfully. Please sign in again.");
 }

 private static void rejectStaff(String role){ if("ADMIN".equals(role)||"SUPER_ADMIN".equals(role)||"SUPPORT".equals(role)) throw new IllegalArgumentException("Staff accounts must sign in from the secure admin console."); }
 @PostMapping("/refresh") public Map<String,Object> refresh(@Valid @RequestBody RefreshRequest r,HttpServletRequest req){return tokens.rotate(r.refreshToken(),req.getHeader("User-Agent"));}
 @PostMapping("/logout") public Map<String,Object> logout(@RequestBody(required=false) Map<String,String> body){tokens.revoke(body==null?null:body.get("refreshToken"));return Map.of("message","Logged out");}

 @GetMapping("/me") public Map<String,Object> me(org.springframework.security.core.Authentication a){
   Map<String,Object> out=new HashMap<>(db.queryForMap("SELECT id,public_id,full_name,phone,email,role,preferred_language,created_at,registration_status,password_hash IS NOT NULL AS has_password FROM users WHERE phone=?",a.getName()));
   Object hp=out.get("has_password"); out.put("has_password",Boolean.TRUE.equals(hp)||(hp instanceof Number n&&n.intValue()!=0));
   out.put("needs_completion",AuthAccounts.INCOMPLETE.equals(out.get("registration_status")));
   out.put("actor",a.getAuthorities().stream().anyMatch(g->"ACTOR_PROVIDER".equals(g.getAuthority()))?"PROVIDER":"CUSTOMER"); return out;
 }
 @PatchMapping("/me") public Map<String,Object> updateMe(@Valid @RequestBody ProfileUpdate p,org.springframework.security.core.Authentication a){
   if (p.fullName()!=null && p.fullName().strip().length()<2) throw new IllegalArgumentException("Enter a name with at least two characters.");
   db.update("""
       UPDATE users SET full_name=COALESCE(?,full_name),
       email=CASE WHEN ? THEN NULLIF(?, '') ELSE email END,
       preferred_language=COALESCE(?,preferred_language) WHERE phone=?
       """,p.fullName()==null?null:p.fullName().strip(),p.email()!=null,p.email()==null?null:p.email().strip(),p.preferredLanguage(),a.getName());
   return me(a);
 }
}
