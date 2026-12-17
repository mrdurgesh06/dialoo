CREATE TABLE revenue_configuration_versions (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  mode VARCHAR(18) NOT NULL,
  cadence VARCHAR(12) NOT NULL,
  validity_days SMALLINT NOT NULL,
  grace_days SMALLINT NOT NULL,
  renewal_enabled BOOLEAN NOT NULL,
  reminder_days SMALLINT NOT NULL,
  commission_percent DECIMAL(5,2) NOT NULL,
  premium_reduction_points DECIMAL(5,2) NOT NULL,
  proposed_effective_from DATETIME NULL,
  created_by BIGINT NOT NULL,
  created_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  CONSTRAINT fk_revenue_draft_actor FOREIGN KEY(created_by) REFERENCES users(id),
  CONSTRAINT chk_revenue_draft_mode CHECK(mode IN ('FREE','SUBSCRIPTION_ONLY','HYBRID')),
  CONSTRAINT chk_revenue_draft_cadence CHECK(cadence IN ('MONTHLY','QUARTERLY','ANNUAL')),
  CONSTRAINT chk_revenue_draft_commission CHECK(premium_reduction_points>=0 AND
      premium_reduction_points<=commission_percent AND commission_percent<=100)
);
