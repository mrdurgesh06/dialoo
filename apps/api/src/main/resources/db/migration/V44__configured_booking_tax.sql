ALTER TABLE service_location_price_policies
  ADD COLUMN tax_mode VARCHAR(12) NOT NULL DEFAULT 'NONE',
  ADD COLUMN tax_percent DECIMAL(5,2) NULL,
  ADD CONSTRAINT chk_location_policy_tax CHECK (
    (tax_mode='NONE' AND tax_percent IS NULL) OR
    (tax_mode IN ('INCLUSIVE','EXCLUSIVE') AND tax_percent IS NOT NULL AND tax_percent>0 AND tax_percent<=100)
  );

CREATE TABLE partner_tax_eligibility_versions (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  provider_id BIGINT NOT NULL,
  eligible BOOLEAN NOT NULL,
  verification_reference VARCHAR(120) NOT NULL,
  effective_from DATETIME NOT NULL,
  effective_until DATETIME NULL,
  created_by BIGINT NOT NULL,
  created_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  CONSTRAINT fk_tax_version_provider FOREIGN KEY(provider_id) REFERENCES providers(id),
  CONSTRAINT fk_tax_version_actor FOREIGN KEY(created_by) REFERENCES users(id),
  CONSTRAINT chk_tax_eligibility_period CHECK(effective_until IS NULL OR effective_until>effective_from),
  INDEX ix_tax_eligibility_lookup(provider_id,effective_from,id)
);

ALTER TABLE booking_price_snapshots
  ADD COLUMN tax_mode VARCHAR(12) NULL,
  ADD COLUMN tax_percent DECIMAL(5,2) NULL,
  ADD COLUMN tax_eligibility_id BIGINT NULL,
  ADD CONSTRAINT fk_snapshot_tax_version FOREIGN KEY(tax_eligibility_id) REFERENCES partner_tax_eligibility_versions(id);

ALTER TABLE booking_additional_work
  ADD COLUMN approved_tax_delta DECIMAL(10,2) NULL;

ALTER TABLE booking_additional_work
  ADD COLUMN proposed_tax_delta DECIMAL(10,2) NULL;
