CREATE TABLE admin_media_metadata (
  kind VARCHAR(20) CHARACTER SET ascii NOT NULL,
  asset_id VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  display_label VARCHAR(120) NULL,
  description VARCHAR(1000) NULL,
  staff_note VARCHAR(1000) NULL,
  PRIMARY KEY (kind, asset_id)
);
