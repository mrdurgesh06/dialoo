ALTER TABLE feature_media
  ADD COLUMN cleanup_failures INT NOT NULL DEFAULT 0,
  ADD COLUMN cleanup_retry_at DATETIME NULL;

CREATE TABLE feature_media_cleanup_totals (
  purpose VARCHAR(32) PRIMARY KEY,
  deleted_assets BIGINT NOT NULL DEFAULT 0,
  deleted_original_bytes BIGINT NOT NULL DEFAULT 0
);
