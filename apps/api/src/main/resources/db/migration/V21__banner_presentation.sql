ALTER TABLE banners
  ADD COLUMN presentation JSON NULL,
  ADD COLUMN mobile_blob_path VARCHAR(200) CHARACTER SET ascii NULL,
  ADD COLUMN desktop_blob_path VARCHAR(200) CHARACTER SET ascii NULL;

CREATE TABLE retired_banner_blobs (
  blob_path VARCHAR(200) CHARACTER SET ascii PRIMARY KEY,
  delete_after DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  INDEX idx_retired_banner_blobs_date (delete_after)
);
