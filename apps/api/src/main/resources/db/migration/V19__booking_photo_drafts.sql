CREATE TABLE booking_photos (
  id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
  owner_id BIGINT NOT NULL,
  booking_id BIGINT NULL,
  blob_path VARCHAR(200) CHARACTER SET ascii NOT NULL UNIQUE,
  content_type VARCHAR(25) NOT NULL,
  size_bytes INT UNSIGNED NOT NULL,
  state ENUM('UPLOADING', 'READY', 'EXPIRED') NOT NULL,
  created_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  expires_at DATETIME NOT NULL,
  CONSTRAINT fk_booking_photo_owner FOREIGN KEY (owner_id) REFERENCES users(id),
  CONSTRAINT fk_booking_photo_booking FOREIGN KEY (booking_id) REFERENCES bookings(id),
  INDEX idx_booking_photo_booking (booking_id, created_at),
  INDEX idx_booking_photo_owner (owner_id, booking_id, expires_at),
  INDEX idx_booking_photo_expiry (booking_id, expires_at)
);
