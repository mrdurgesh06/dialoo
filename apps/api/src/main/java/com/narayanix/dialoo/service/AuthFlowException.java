package com.narayanix.dialoo.service;

/**
 * An authentication outcome the client must act on, with a stable machine-readable {@code code}
 * (for example NOT_REGISTERED sends the person to Create Account). The English message stays human readable
 * for older app versions, which only show {@code error}.
 */
public class AuthFlowException extends RuntimeException {
  private final int status;
  private final String code;

  public AuthFlowException(int status, String code, String message) {
    super(message);
    this.status = status;
    this.code = code;
  }

  public int status() { return status; }
  public String code() { return code; }

  public static AuthFlowException notRegistered() {
    return new AuthFlowException(404, "NOT_REGISTERED", "This mobile number is not registered. Please create an account.");
  }
  public static AuthFlowException disabled() {
    return new AuthFlowException(403, "ACCOUNT_DISABLED", "This account is disabled. Please contact support.");
  }
  public static AuthFlowException alreadyRegistered() {
    return new AuthFlowException(409, "ALREADY_REGISTERED", "This mobile number is already registered. Please log in.");
  }
}
