ALTER TABLE users ADD COLUMN phone_epoch BIGINT NOT NULL DEFAULT 0;
ALTER TABLE refresh_tokens ADD COLUMN phone_epoch BIGINT NOT NULL DEFAULT 0;

CREATE TABLE mobile_token_fences (
  mobile CHAR(10) CHARACTER SET ascii PRIMARY KEY
);

CREATE TABLE mobile_change_requests (
  id CHAR(19) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
  user_id BIGINT NOT NULL,
  old_phone VARCHAR(20) NOT NULL,
  new_phone CHAR(10) CHARACTER SET ascii NOT NULL,
  expires_at DATETIME NOT NULL,
  used_at DATETIME NULL,
  CONSTRAINT fk_mobile_change_user FOREIGN KEY (user_id) REFERENCES users(id),
  INDEX idx_mobile_change_expiry (expires_at),
  INDEX idx_mobile_change_user (user_id,expires_at)
);
