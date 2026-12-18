CREATE TABLE push_installations (
  installation_hash BINARY(32) PRIMARY KEY,
  operation_revision BIGINT NOT NULL DEFAULT 0,
  user_id BIGINT NULL,
  actor VARCHAR(16) NULL,
  active_token VARCHAR(255) NULL
);
ALTER TABLE device_tokens ADD COLUMN installation_hash BINARY(32) NULL;

ALTER TABLE bookings
  ADD COLUMN submission_key BINARY(32) NULL,
  ADD COLUMN submission_payload BINARY(32) NULL,
  ADD UNIQUE KEY uq_booking_submission (customer_id, submission_key);

CREATE TABLE revenue_schedule_lock (
  id TINYINT PRIMARY KEY
);
INSERT INTO revenue_schedule_lock(id) VALUES (1);
