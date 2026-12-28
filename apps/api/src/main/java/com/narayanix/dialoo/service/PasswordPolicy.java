package com.narayanix.dialoo.service;

import java.security.SecureRandom;

/** One place for the staff password rules and for generating one-time temporary passwords. */
public final class PasswordPolicy {
  private PasswordPolicy() {}
  private static final SecureRandom RANDOM = new SecureRandom();
  private static final String UPPER = "ABCDEFGHJKLMNPQRSTUVWXYZ", LOWER = "abcdefghijkmnopqrstuvwxyz", DIGIT = "23456789", SPECIAL = "@#$%&*!?";

  /** Throws IllegalArgumentException with a clear message when the password is too weak. */
  public static void check(String pw) {
    if (pw == null || pw.length() < 12) throw new IllegalArgumentException("Password must be at least 12 characters.");
    if (pw.getBytes(java.nio.charset.StandardCharsets.UTF_8).length > 72) throw new IllegalArgumentException("Password is too long (maximum 72 characters).");
    if (!pw.matches(".*[a-z].*") || !pw.matches(".*[A-Z].*") || !pw.matches(".*[0-9].*") || !pw.matches(".*[^A-Za-z0-9].*"))
      throw new IllegalArgumentException("Password needs a small letter, a CAPITAL letter, a number and a symbol (like @ # $ !).");
    if (!pw.equals(pw.trim())) throw new IllegalArgumentException("Password cannot start or end with a space.");
  }

  private static final java.util.Set<String> COMMON = java.util.Set.of(
      "password", "password1", "password123", "12345678", "123456789", "1234567890", "qwerty123", "abcd1234", "abc12345",
      "iloveyou1", "welcome1", "welcome123", "admin123", "dialoo123", "india123", "11111111", "00000000", "87654321", "pass1234");

  /**
   * Rules for Customer and Partner account passwords: 8 to 72 bytes (the BCrypt limit), at least one letter and one
   * number, no leading or trailing space, not a well-known password and not the mobile number itself.
   * Existing passwords are never re-checked at sign-in; this applies when a password is set or changed.
   */
  public static void checkAccount(String pw, String mobile) {
    if (pw == null || pw.length() < 8) throw new IllegalArgumentException("Password must be at least 8 characters.");
    if (pw.getBytes(java.nio.charset.StandardCharsets.UTF_8).length > 72) throw new IllegalArgumentException("Password is too long (maximum 72 characters).");
    if (!pw.equals(pw.strip())) throw new IllegalArgumentException("Password cannot start or end with a space.");
    if (!pw.matches(".*[A-Za-z].*") || !pw.matches(".*[0-9].*")) throw new IllegalArgumentException("Password needs at least one letter and one number.");
    if (COMMON.contains(pw.toLowerCase(java.util.Locale.ROOT))) throw new IllegalArgumentException("This password is too common. Choose a stronger one.");
    if (mobile != null && !mobile.isBlank() && pw.replaceAll("[^0-9]", "").contains(mobile)) throw new IllegalArgumentException("Password cannot contain your mobile number.");
  }

  /** 14-character temporary password that always satisfies check() and avoids look-alike characters. */
  public static String generateTemp() {
    String all = UPPER + LOWER + DIGIT + SPECIAL;
    StringBuilder sb = new StringBuilder();
    sb.append(pick(UPPER)).append(pick(LOWER)).append(pick(DIGIT)).append(pick(SPECIAL));
    while (sb.length() < 14) sb.append(pick(all));
    char[] c = sb.toString().toCharArray();
    for (int i = c.length - 1; i > 0; i--) { int j = RANDOM.nextInt(i + 1); char t = c[i]; c[i] = c[j]; c[j] = t; }
    return new String(c);
  }
  private static char pick(String s) { return s.charAt(RANDOM.nextInt(s.length())); }
}
