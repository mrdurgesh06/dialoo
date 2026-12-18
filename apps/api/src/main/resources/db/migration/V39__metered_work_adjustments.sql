ALTER TABLE booking_price_snapshots ADD COLUMN billing_increment_minutes SMALLINT NULL;

ALTER TABLE booking_additional_work
  ADD COLUMN additional_billable_minutes SMALLINT NULL,
  ADD COLUMN additional_billable_units DECIMAL(8,2) NULL,
  ADD COLUMN agreed_metered_rate DECIMAL(10,2) NULL,
  ADD COLUMN agreed_metered_unit VARCHAR(40) NULL;
