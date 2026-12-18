ALTER TABLE services
  ADD COLUMN pricing_type VARCHAR(16) NOT NULL DEFAULT 'FIXED_PRICE',
  ADD COLUMN min_billable_minutes SMALLINT NULL,
  ADD COLUMN estimated_billable_minutes SMALLINT NULL,
  ADD COLUMN billing_increment_minutes SMALLINT NULL,
  ADD COLUMN unit_label VARCHAR(40) NULL,
  ADD COLUMN min_billable_units DECIMAL(8,2) NULL,
  ADD CONSTRAINT chk_service_pricing_type CHECK (pricing_type IN ('FIXED_PRICE','HOURLY','UNIT_BASED')),
  ADD CONSTRAINT chk_hourly_service_basis CHECK (pricing_type <> 'HOURLY' OR (
    min_billable_minutes IS NOT NULL AND min_billable_minutes BETWEEN 1 AND 10080
    AND estimated_billable_minutes IS NOT NULL AND estimated_billable_minutes BETWEEN 1 AND 10080
    AND billing_increment_minutes IS NOT NULL AND billing_increment_minutes BETWEEN 1 AND 1440
  )),
  ADD CONSTRAINT chk_unit_service_basis CHECK (pricing_type <> 'UNIT_BASED' OR (
    unit_label IS NOT NULL AND CHAR_LENGTH(TRIM(unit_label)) > 0
    AND min_billable_units IS NOT NULL AND min_billable_units > 0
  ));

ALTER TABLE booking_price_snapshots
  ADD COLUMN pricing_type VARCHAR(16) NULL,
  ADD COLUMN unit_rate DECIMAL(10,2) NULL,
  ADD COLUMN billable_minutes SMALLINT NULL,
  ADD COLUMN unit_label VARCHAR(40) NULL,
  ADD COLUMN billable_units DECIMAL(8,2) NULL;
