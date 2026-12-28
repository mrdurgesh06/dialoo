-- Verified registration (Dialoo marketplace update, phase 1).
-- No account is created or activated before its mobile number passes a REGISTRATION OTP.
-- Existing users, bookings and payments are never deleted or recreated: legacy accounts are only flagged.

-- COMPLETE: normal account. INCOMPLETE: legacy account created by the old OTP-only login (no password and/or the
-- placeholder name). An INCOMPLETE account can sign in, but every protected API is refused until the person
-- completes the account (name + password) after proving the mobile number again.
ALTER TABLE users
  ADD COLUMN registration_status VARCHAR(16) NOT NULL DEFAULT 'COMPLETE',
  ADD COLUMN phone_verified_at DATETIME NULL,
  ADD COLUMN profile_completed_at DATETIME NULL,
  ADD CONSTRAINT chk_users_registration_status CHECK (registration_status IN ('COMPLETE','INCOMPLETE'));

UPDATE users SET registration_status='INCOMPLETE'
 WHERE role NOT IN ('ADMIN','SUPER_ADMIN','SUPPORT')
   AND (password_hash IS NULL OR full_name='Dialoo User' OR CHAR_LENGTH(TRIM(full_name))<2);

-- Accounts that already signed in with an OTP have proven their number at least once.
UPDATE users u SET phone_verified_at=COALESCE(u.last_login_at,u.created_at)
 WHERE u.phone_verified_at IS NULL
   AND EXISTS (SELECT 1 FROM otp_verifications o WHERE o.mobile_number=u.phone AND o.verified_at IS NOT NULL);

-- A sign-up in progress. The password is already BCrypt-hashed; the session id is stored only as a SHA-256 hash.
-- Nothing here is an account: a row becomes a user only after its REGISTRATION OTP is verified.
CREATE TABLE registration_sessions (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  token_hash CHAR(64) CHARACTER SET ascii NOT NULL,
  mobile CHAR(10) CHARACTER SET ascii NOT NULL,
  full_name VARCHAR(120) NOT NULL,
  email VARCHAR(190) NULL,
  password_hash VARCHAR(100) NOT NULL,
  actor VARCHAR(16) NOT NULL DEFAULT 'CUSTOMER',
  terms_version VARCHAR(20) NOT NULL,
  status VARCHAR(16) NOT NULL DEFAULT 'PENDING',
  user_id BIGINT NULL,
  request_ip VARCHAR(64) NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  expires_at DATETIME NOT NULL,
  completed_at DATETIME NULL,
  UNIQUE KEY uq_registration_token (token_hash),
  KEY idx_registration_mobile (mobile, status, expires_at),
  CONSTRAINT fk_registration_user FOREIGN KEY (user_id) REFERENCES users(id),
  CONSTRAINT chk_registration_status CHECK (status IN ('PENDING','COMPLETED','CANCELLED')),
  CONSTRAINT chk_registration_actor CHECK (actor IN ('CUSTOMER','PROVIDER'))
);

-- MSG91 widget access tokens are single use across every API instance and restart, and are bound to the flow
-- (purpose) that consumed them. Only a SHA-256 fingerprint of the token is kept.
CREATE TABLE otp_widget_token_uses (
  fingerprint CHAR(64) CHARACTER SET ascii PRIMARY KEY,
  purpose VARCHAR(20) NOT NULL,
  mobile CHAR(10) CHARACTER SET ascii NULL,
  used_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_widget_token_used (used_at)
);
