-- Save-and-resume for the Dialoo Partner onboarding wizard (marketplace update, phase 3).
-- One draft per account, removed when the application is submitted. Nothing here grants partner rights.
CREATE TABLE partner_onboarding_progress (
  user_id BIGINT PRIMARY KEY,
  step TINYINT NOT NULL DEFAULT 3,
  data JSON NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_onboarding_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT chk_onboarding_step CHECK (step BETWEEN 3 AND 10)
);

-- Admin review of a partner's qualification for a service: who decided and when.
ALTER TABLE provider_services
  ADD COLUMN qualification_reviewed_by BIGINT NULL,
  ADD COLUMN qualification_reviewed_at TIMESTAMP NULL;
