ALTER TABLE booking_photos
  ADD COLUMN poster_blob_path VARCHAR(512) NULL,
  ADD COLUMN poster_size_bytes INT UNSIGNED NOT NULL DEFAULT 0;
