CREATE TABLE profile_media (
  id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
  blob_path VARCHAR(200) CHARACTER SET ascii NOT NULL UNIQUE,
  created_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  retire_after DATETIME NULL,
  INDEX idx_profile_media_cleanup (retire_after)
);

CREATE TABLE profile_avatars (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  media_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  name VARCHAR(100) NOT NULL,
  name_hi VARCHAR(100) NULL,
  category VARCHAR(60) NOT NULL,
  audience ENUM('CUSTOMER','PROVIDER','BOTH') NOT NULL,
  display_order INT NOT NULL DEFAULT 100,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  CONSTRAINT fk_avatar_media FOREIGN KEY (media_id) REFERENCES profile_media(id),
  INDEX idx_avatar_visibility (active,audience,display_order,id)
);

CREATE TABLE account_profile_appearance (
  user_id BIGINT NOT NULL,
  actor ENUM('CUSTOMER','PROVIDER') NOT NULL,
  avatar_id BIGINT NULL,
  photo_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,
  PRIMARY KEY (user_id,actor),
  CONSTRAINT fk_appearance_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_appearance_avatar FOREIGN KEY (avatar_id) REFERENCES profile_avatars(id) ON DELETE SET NULL,
  CONSTRAINT fk_appearance_photo FOREIGN KEY (photo_id) REFERENCES profile_media(id)
);
