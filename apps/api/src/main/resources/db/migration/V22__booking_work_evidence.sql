ALTER TABLE booking_photos
  ADD COLUMN purpose ENUM('ATTACHMENT', 'BEFORE', 'AFTER') NOT NULL DEFAULT 'ATTACHMENT',
  ADD INDEX idx_booking_photo_purpose (booking_id, purpose, state);

ALTER TABLE categories
  ADD COLUMN before_photo_required BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN after_photo_required BOOLEAN NOT NULL DEFAULT FALSE;

ALTER TABLE services
  ADD COLUMN before_photo_policy ENUM('INHERIT', 'OPTIONAL', 'REQUIRED') NOT NULL DEFAULT 'INHERIT',
  ADD COLUMN after_photo_policy ENUM('INHERIT', 'OPTIONAL', 'REQUIRED') NOT NULL DEFAULT 'INHERIT';
