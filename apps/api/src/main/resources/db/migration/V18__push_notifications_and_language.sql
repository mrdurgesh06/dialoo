-- V18: push notifications (FCM). Additive only: no existing column or table is dropped or rewritten.
-- (users.preferred_language already exists and is kept in sync by PATCH /auth/me; push text reads it.)

-- device_tokens (V6) already has user_id, token (unique), platform, created_at. Add what multi-device FCM needs.
ALTER TABLE device_tokens
  ADD COLUMN actor VARCHAR(10) NULL,                 -- CUSTOMER / PROVIDER session that registered the token
  ADD COLUMN language VARCHAR(5) NULL,
  ADD COLUMN last_seen_at DATETIME NULL,
  ADD COLUMN disabled_at DATETIME NULL,
  ADD INDEX idx_dt_user_active (user_id, disabled_at);

-- One notification row per (user, dedupe_key): a retried transition can never create a second entry or a second push.
ALTER TABLE notifications
  ADD COLUMN dedupe_key VARCHAR(100) NULL,
  ADD UNIQUE KEY uq_notif_dedupe (user_id, dedupe_key);

CREATE TABLE notification_deliveries (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  notification_id BIGINT NOT NULL,
  device_token_id BIGINT NULL,
  status VARCHAR(12) NOT NULL,                       -- SENT / FAILED / INVALID_TOKEN / SKIPPED
  attempts INT NOT NULL DEFAULT 1,
  error VARCHAR(255) NULL,
  created_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  INDEX idx_nd_notification (notification_id),
  INDEX idx_nd_created (created_at),
  CONSTRAINT fk_nd_notification FOREIGN KEY (notification_id) REFERENCES notifications(id) ON DELETE CASCADE
);
