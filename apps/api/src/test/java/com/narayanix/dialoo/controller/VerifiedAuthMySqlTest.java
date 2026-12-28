package com.narayanix.dialoo.controller;

import com.narayanix.dialoo.service.AuditService;
import com.narayanix.dialoo.service.AuthAccounts;
import com.narayanix.dialoo.service.AuthFlowException;
import com.narayanix.dialoo.service.JwtService;
import com.narayanix.dialoo.service.Msg91WidgetVerifier;
import com.narayanix.dialoo.service.OtpService;
import com.narayanix.dialoo.service.PasswordResetService;
import com.narayanix.dialoo.service.RegistrationService;
import com.narayanix.dialoo.service.SmsSender;
import com.narayanix.dialoo.service.TokenService;
import jakarta.servlet.http.HttpServletRequest;
import java.security.SecureRandom;
import java.util.HexFormat;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.function.Consumer;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.transaction.support.TransactionTemplate;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

/** Registration, OTP sign-in, password reset and legacy-account rules against real MySQL and the real migrations. */
@EnabledIfEnvironmentVariable(named = "DIALOO_TEST_MYSQL_URL", matches = "jdbc:mysql://127\\.0\\.0\\.1:33306/dialoo_r13_[a-z0-9_]+")
class VerifiedAuthMySqlTest {
  private static final SecureRandom RANDOM = new SecureRandom();
  private static JdbcTemplate db;
  private static AuthController auth;
  private static OtpService otp;
  private static final BCryptPasswordEncoder ENCODER = new BCryptPasswordEncoder(4);

  @BeforeAll
  static void wire() {
    var source = new DriverManagerDataSource(System.getenv("DIALOO_TEST_MYSQL_URL"),
        System.getenv("DIALOO_TEST_MYSQL_USER"), System.getenv("DIALOO_TEST_MYSQL_PASSWORD"));
    Flyway.configure().dataSource(source).locations("classpath:db/migration").load().migrate();
    db = new JdbcTemplate(source);
    var tx = new TransactionTemplate(new DataSourceTransactionManager(source));
    otp = new OtpService(db, mock(SmsSender.class), "disposable-test-secret-disposable-test", 300, 0, 50, 5, 10_000, true);
    var tokens = new TokenService(db, new JwtService("disposable-jwt-secret-of-at-least-32-bytes!!", 60), 30);
    var widget = new Msg91WidgetVerifier("", "", "", "", "", "", ""); // local OTP mode
    var accounts = new AuthAccounts(db, tokens);
    var audit = new AuditService(db);
    var registration = new RegistrationService(db, ENCODER, otp, widget, accounts, audit, tx);
    auth = new AuthController(db, ENCODER, tokens, otp, audit, widget, new PasswordResetService(db, ENCODER), accounts, registration);
  }

  private static String mobile() { return "9" + String.format(Locale.ROOT, "%09d", RANDOM.nextInt(1_000_000_000)); }
  private static HttpServletRequest req() {
    var r = mock(HttpServletRequest.class);
    when(r.getRemoteAddr()).thenReturn("10." + RANDOM.nextInt(250) + "." + RANDOM.nextInt(250) + "." + RANDOM.nextInt(250));
    return r;
  }
  private static Authentication session(String phone) {
    return new UsernamePasswordAuthenticationToken(phone, null, List.of(new SimpleGrantedAuthority("ACTOR_CUSTOMER")));
  }
  private static int users(String mobile) { return db.queryForObject("SELECT COUNT(*) FROM users WHERE phone=?", Integer.class, mobile); }
  private static String code(AuthFlowException e) { return e.code(); }

  private static Map<String, Object> start(String mobile, String password) {
    return auth.registerStart(new AuthController.RegisterStart("Asha Verma", mobile, null, password, password, true, "CUSTOMER"), req());
  }

  @Test
  void otpLoginNeverCreatesAnAccountForAnUnknownNumber() {
    String m = mobile();
    var e = assertThrows(AuthFlowException.class, () -> auth.otpRequest(new AuthController.OtpRequest(m, null), req()));
    assertEquals("NOT_REGISTERED", code(e));
    assertEquals(404, e.status());
    assertThrows(AuthFlowException.class, () -> auth.otpVerify(new AuthController.OtpVerify(m, "123456", "CUSTOMER", true), req()));
    assertEquals(0, users(m));
    assertEquals(0, db.queryForObject("SELECT COUNT(*) FROM otp_verifications WHERE mobile_number=?", Integer.class, m));
  }

  @Test
  void legacyRegisterWithoutOtpIsRefused() {
    var e = assertThrows(AuthFlowException.class, () -> auth.register(Map.of("fullName", "X Y", "phone", mobile(), "password", "abc12345x")));
    assertEquals("APP_UPDATE_REQUIRED", code(e));
  }

  @Test
  void registrationCreatesTheAccountOnlyAfterTheRegistrationOtp() {
    String m = mobile();
    var started = start(m, "Sunrise42");
    assertEquals(0, users(m), "no account before the OTP");
    String id = (String) started.get("registrationId");
    String good = (String) started.get("devOtp");
    String wrong = good.equals("000000") ? "111111" : "000000";
    assertThrows(IllegalArgumentException.class, () -> auth.registerVerify(new AuthController.RegisterVerify(id, wrong, null), req()));
    assertEquals(0, users(m));

    var result = auth.registerVerify(new AuthController.RegisterVerify(id, good, null), req());
    assertNotNull(result.get("token"));
    assertEquals(Boolean.TRUE, result.get("isNewUser"));
    assertEquals(Boolean.FALSE, result.get("needsCompletion"));
    var row = db.queryForMap("SELECT full_name,role,registration_status,phone_verified_at,password_hash FROM users WHERE phone=?", m);
    assertEquals("Asha Verma", row.get("full_name"));
    assertEquals("CUSTOMER", row.get("role"));
    assertEquals("COMPLETE", row.get("registration_status"));
    assertNotNull(row.get("phone_verified_at"));
    assertTrue(ENCODER.matches("Sunrise42", (String) row.get("password_hash")));

    // The session is single use and the number can't be registered twice.
    assertThrows(AuthFlowException.class, () -> auth.registerVerify(new AuthController.RegisterVerify(id, good, null), req()));
    var again = assertThrows(AuthFlowException.class, () -> start(m, "Sunrise42"));
    assertEquals("ALREADY_REGISTERED", code(again));
    assertEquals(1, users(m));

    // Password login now works; OTP login is offered for the registered number.
    assertNotNull(auth.login(new AuthController.Login(m, "Sunrise42", "PROVIDER", true), req()).get("token"));
    assertEquals("local", auth.otpRequest(new AuthController.OtpRequest(m, null), req()).get("otpMode"));
  }

  @Test
  void otpCodesAreBoundToTheirPurpose() {
    String m = mobile();
    var started = start(m, "Harbour77");
    String registrationCode = (String) started.get("devOtp");
    // A REGISTRATION code is not a LOGIN or PASSWORD_RESET code.
    assertThrows(IllegalArgumentException.class, () -> otp.verify(m, registrationCode, "LOGIN"));
    assertThrows(IllegalArgumentException.class, () -> otp.verify(m, registrationCode, "PASSWORD_RESET"));
    auth.registerVerify(new AuthController.RegisterVerify((String) started.get("registrationId"), registrationCode, null), req());

    String loginCode = (String) auth.otpRequest(new AuthController.OtpRequest(m, null), req()).get("devOtp");
    assertThrows(IllegalArgumentException.class,
        () -> auth.forgotReset(new AuthController.PasswordReset(m, loginCode, "Lighthouse88"), req()));
    assertThrows(IllegalArgumentException.class, () -> auth.otpRequest(new AuthController.OtpRequest(m, "PASSWORD_RESET"), req()));
    var login = auth.otpVerify(new AuthController.OtpVerify(m, loginCode, "CUSTOMER", true), req());
    assertEquals(Boolean.FALSE, login.get("isNewUser"));
  }

  @Test
  void weakMismatchedOrUnacceptedRegistrationsAreRejected() {
    String m = mobile();
    assertThrows(IllegalArgumentException.class, () -> start(m, "short1"));
    assertThrows(IllegalArgumentException.class, () -> start(m, "onlyletters"));
    assertThrows(IllegalArgumentException.class, () -> start(m, "password123"));
    assertThrows(IllegalArgumentException.class, () -> start(m, "x" + m));
    assertThrows(IllegalArgumentException.class, () -> auth.registerStart(
        new AuthController.RegisterStart("Asha Verma", m, null, "Sunrise42", "Sunrise43", true, "CUSTOMER"), req()));
    assertThrows(IllegalArgumentException.class, () -> auth.registerStart(
        new AuthController.RegisterStart("Asha Verma", m, null, "Sunrise42", "Sunrise42", false, "CUSTOMER"), req()));
    assertThrows(IllegalArgumentException.class, () -> auth.registerStart(
        new AuthController.RegisterStart("Asha Verma", m, "not-an-email", "Sunrise42", "Sunrise42", true, "CUSTOMER"), req()));
    assertEquals(0, db.queryForObject("SELECT COUNT(*) FROM registration_sessions WHERE mobile=?", Integer.class, m));
  }

  @Test
  void expiredRegistrationMustRestart() {
    String m = mobile();
    var started = start(m, "Monsoon31");
    db.update("UPDATE registration_sessions SET expires_at=DATE_SUB(UTC_TIMESTAMP(), INTERVAL 1 MINUTE) WHERE mobile=?", m);
    var e = assertThrows(AuthFlowException.class, () -> auth.registerVerify(
        new AuthController.RegisterVerify((String) started.get("registrationId"), (String) started.get("devOtp"), null), req()));
    assertEquals("REGISTRATION_EXPIRED", code(e));
    assertEquals(0, users(m));
  }

  @Test
  void legacyIncompleteAccountIsCompletedInPlaceKeepingItsId() {
    String m = mobile();
    db.update("INSERT INTO users(full_name,phone,password_hash,role,registration_status) VALUES('Dialoo User',?,NULL,'CUSTOMER','INCOMPLETE')", m);
    long legacyId = db.queryForObject("SELECT id FROM users WHERE phone=?", Long.class, m);

    // OTP sign-in works but flags the account for completion.
    String loginCode = (String) auth.otpRequest(new AuthController.OtpRequest(m, null), req()).get("devOtp");
    var signedIn = auth.otpVerify(new AuthController.OtpVerify(m, loginCode, "CUSTOMER", true), req());
    assertEquals(Boolean.TRUE, signedIn.get("needsCompletion"));

    assertThrows(IllegalArgumentException.class, () -> auth.completeProfile(
        new AuthController.CompleteProfile("Dialoo User", null, "Garden2024", "Garden2024"), session(m), req()));
    assertThrows(IllegalArgumentException.class, () -> auth.completeProfile(
        new AuthController.CompleteProfile("Ravi Kumar", null, null, null), session(m), req()), "a password is required");
    var me = auth.completeProfile(new AuthController.CompleteProfile("Ravi Kumar", "ravi." + m + "@example.com", "Garden2024", "Garden2024"), session(m), req());
    assertEquals(Boolean.FALSE, me.get("needs_completion"));
    assertEquals(legacyId, ((Number) me.get("id")).longValue());
    assertEquals(1, users(m));
    assertNotNull(auth.login(new AuthController.Login(m, "Garden2024", "CUSTOMER", true), req()).get("token"));
  }

  @Test
  void registeringALegacyNumberUpgradesTheSameAccount() {
    String m = mobile();
    db.update("INSERT INTO users(full_name,phone,password_hash,role,registration_status) VALUES('Dialoo User',?,NULL,'CUSTOMER','INCOMPLETE')", m);
    long legacyId = db.queryForObject("SELECT id FROM users WHERE phone=?", Long.class, m);
    var started = start(m, "Tulip5566");
    auth.registerVerify(new AuthController.RegisterVerify((String) started.get("registrationId"), (String) started.get("devOtp"), null), req());
    var row = db.queryForMap("SELECT id,full_name,registration_status FROM users WHERE phone=?", m);
    assertEquals(legacyId, ((Number) row.get("id")).longValue());
    assertEquals("Asha Verma", row.get("full_name"));
    assertEquals("COMPLETE", row.get("registration_status"));
  }

  @Test
  void disabledAccountsCannotSignInOrRegisterAgain() {
    String m = mobile();
    db.update("INSERT INTO users(full_name,phone,password_hash,role,enabled) VALUES('Blocked Person',?,?,'CUSTOMER',FALSE)", m, ENCODER.encode("Blocked123"));
    assertEquals("ACCOUNT_DISABLED", code(assertThrows(AuthFlowException.class, () -> auth.otpRequest(new AuthController.OtpRequest(m, null), req()))));
    assertEquals("ACCOUNT_DISABLED", code(assertThrows(AuthFlowException.class, () -> start(m, "Another123"))));
    assertEquals("ACCOUNT_DISABLED", code(assertThrows(AuthFlowException.class, () -> auth.login(new AuthController.Login(m, "Blocked123", "CUSTOMER", true), req()))));
    assertThrows(IllegalArgumentException.class, () -> auth.login(new AuthController.Login(m, "WrongPass1", "CUSTOMER", true), req()));
  }

  @Test
  void passwordResetIsPrivacyAwareSingleUseAndSignsOutEverywhere() {
    String unknown = mobile();
    var generic = auth.forgotRequest(new AuthController.ForgotRequest(unknown), req());
    assertNull(generic.get("devOtp"));
    assertEquals(0, db.queryForObject("SELECT COUNT(*) FROM otp_verifications WHERE mobile_number=?", Integer.class, unknown));

    String m = mobile();
    var started = start(m, "Mango1234");
    auth.registerVerify(new AuthController.RegisterVerify((String) started.get("registrationId"), (String) started.get("devOtp"), null), req());
    String refresh = (String) auth.login(new AuthController.Login(m, "Mango1234", "CUSTOMER", true), req()).get("refreshToken");
    var issued = auth.forgotRequest(new AuthController.ForgotRequest(m), req());
    assertEquals(generic.get("message"), issued.get("message"));
    String resetCode = (String) issued.get("devOtp");
    assertThrows(IllegalArgumentException.class, () -> auth.forgotReset(new AuthController.PasswordReset(m, resetCode, "weak"), req()));
    auth.forgotReset(new AuthController.PasswordReset(m, resetCode, "Papaya5678"), req());
    assertThrows(IllegalArgumentException.class, () -> auth.forgotReset(new AuthController.PasswordReset(m, resetCode, "Guava9012"), req()), "single use");
    assertThrows(IllegalArgumentException.class, () -> auth.login(new AuthController.Login(m, "Mango1234", "CUSTOMER", true), req()));
    assertNotNull(auth.login(new AuthController.Login(m, "Papaya5678", "CUSTOMER", true), req()).get("token"));
    assertThrows(IllegalArgumentException.class, () -> auth.refresh(new AuthController.RefreshRequest(refresh), req()), "old sessions revoked");
  }

  /** V56 flags legacy OTP-only accounts and leaves staff and normal accounts untouched. */
  @Test
  void migrationFlagsOnlyLegacyAccounts() {
    withDisposableSchema("v56", source -> {
      var flyway = Flyway.configure().dataSource(source).locations("classpath:db/migration");
      flyway.target("55").load().migrate();
      var s = new JdbcTemplate(source);
      s.update("INSERT INTO users(full_name,phone,password_hash,role) VALUES('Dialoo User','9000000001',NULL,'CUSTOMER')");
      s.update("INSERT INTO users(full_name,phone,password_hash,role) VALUES('Real Name','9000000002',NULL,'CUSTOMER')");
      s.update("INSERT INTO users(full_name,phone,password_hash,role) VALUES('Dialoo User','9000000003','$2a$10$x','PROVIDER')");
      s.update("INSERT INTO users(full_name,phone,password_hash,role) VALUES('Normal Person','9000000004','$2a$10$x','CUSTOMER')");
      s.update("INSERT INTO users(full_name,phone,password_hash,role) VALUES('Staff Person','9000000005',NULL,'ADMIN')");
      s.update("INSERT INTO otp_verifications(mobile_number,otp_hash,purpose,expires_at,verified_at) VALUES('9000000001',REPEAT('a',64),'LOGIN',UTC_TIMESTAMP(),UTC_TIMESTAMP())");
      Flyway.configure().dataSource(source).locations("classpath:db/migration").load().migrate();
      Map<String, String> status = new java.util.HashMap<>();
      s.queryForList("SELECT phone,registration_status FROM users").forEach(r -> status.put((String) r.get("phone"), (String) r.get("registration_status")));
      assertEquals("INCOMPLETE", status.get("9000000001"));
      assertEquals("INCOMPLETE", status.get("9000000002"));
      assertEquals("INCOMPLETE", status.get("9000000003"));
      assertEquals("COMPLETE", status.get("9000000004"));
      assertEquals("COMPLETE", status.get("9000000005"));
      assertNotNull(s.queryForObject("SELECT phone_verified_at FROM users WHERE phone='9000000001'", Object.class));
      assertEquals(5, s.queryForObject("SELECT COUNT(*) FROM users", Integer.class), "no account deleted or recreated");
    });
  }

  private static void withDisposableSchema(String purpose, Consumer<DriverManagerDataSource> body) {
    String base = System.getenv("DIALOO_TEST_MYSQL_URL");
    String user = System.getenv("DIALOO_TEST_MYSQL_USER");
    String password = System.getenv("DIALOO_TEST_MYSQL_PASSWORD");
    byte[] b = new byte[4]; RANDOM.nextBytes(b);
    String schema = "dialoo_r13_" + purpose + "_" + HexFormat.of().formatHex(b);
    var admin = new JdbcTemplate(new DriverManagerDataSource(base, user, password));
    admin.execute("CREATE DATABASE " + schema + " CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci");
    try {
      body.accept(new DriverManagerDataSource(base.replaceFirst("/dialoo_r13_[a-z0-9_]+", "/" + schema), user, password));
    } finally {
      admin.execute("DROP DATABASE " + schema);
    }
  }
}
