CREATE TABLE partner_portfolio (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  provider_id BIGINT NOT NULL,
  category_id BIGINT NOT NULL,
  title VARCHAR(160) NOT NULL,
  description VARCHAR(2000) NOT NULL,
  completed_on DATE NOT NULL,
  display_order INT NOT NULL DEFAULT 100,
  visible BOOLEAN NOT NULL DEFAULT FALSE,
  moderation ENUM('PENDING','APPROVED','REJECTED') NOT NULL DEFAULT 'PENDING',
  created_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  CONSTRAINT fk_portfolio_provider FOREIGN KEY (provider_id) REFERENCES providers(id),
  CONSTRAINT fk_portfolio_category FOREIGN KEY (category_id) REFERENCES categories(id),
  INDEX idx_portfolio_public (provider_id,visible,moderation,display_order,id),
  INDEX idx_portfolio_moderation (moderation,id)
);

CREATE TABLE feature_media (
  id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
  uploader_id BIGINT NOT NULL,
  purpose ENUM('PORTFOLIO','REVIEW','COMPLAINT') NOT NULL,
  portfolio_id BIGINT NULL,
  review_id BIGINT NULL,
  complaint_id BIGINT NULL,
  blob_path VARCHAR(200) CHARACTER SET ascii NOT NULL UNIQUE,
  content_type VARCHAR(25) NOT NULL,
  ready BOOLEAN NOT NULL DEFAULT FALSE,
  created_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  expires_at DATETIME NULL,
  CONSTRAINT fk_feature_media_uploader FOREIGN KEY (uploader_id) REFERENCES users(id),
  CONSTRAINT fk_feature_media_portfolio FOREIGN KEY (portfolio_id) REFERENCES partner_portfolio(id),
  CONSTRAINT fk_feature_media_review FOREIGN KEY (review_id) REFERENCES reviews(id),
  CONSTRAINT fk_feature_media_complaint FOREIGN KEY (complaint_id) REFERENCES booking_complaints(id),
  CONSTRAINT chk_feature_media_parent CHECK (
    (portfolio_id IS NULL OR purpose='PORTFOLIO') AND
    (review_id IS NULL OR purpose='REVIEW') AND
    (complaint_id IS NULL OR purpose='COMPLAINT')
  ),
  INDEX idx_feature_media_cleanup (expires_at),
  INDEX idx_feature_media_owner (uploader_id,created_at),
  INDEX idx_feature_media_portfolio (portfolio_id,id),
  INDEX idx_feature_media_review (review_id,id),
  INDEX idx_feature_media_complaint (complaint_id,id)
);
