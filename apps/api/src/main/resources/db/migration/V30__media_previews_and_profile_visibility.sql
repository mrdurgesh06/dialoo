ALTER TABLE account_profile_appearance ADD COLUMN publish_photo BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE feature_media ADD COLUMN thumbnail_path VARCHAR(220) CHARACTER SET ascii NULL;
