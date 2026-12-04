ALTER TABLE providers
  ADD COLUMN avatar_index TINYINT UNSIGNED NULL,
  ADD CONSTRAINT chk_provider_avatar_index CHECK (avatar_index BETWEEN 0 AND 7);
