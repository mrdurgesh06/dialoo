CREATE TABLE booking_price_snapshots (
  booking_id BIGINT NOT NULL PRIMARY KEY,
  provider_id BIGINT NOT NULL,
  service_id BIGINT NULL,
  service_name VARCHAR(180) NULL,
  labour_amount DECIMAL(10,2) NOT NULL,
  travel_amount DECIMAL(10,2) NOT NULL,
  tax_amount DECIMAL(10,2) NOT NULL,
  discount_amount DECIMAL(10,2) NOT NULL,
  original_total DECIMAL(10,2) NOT NULL,
  revenue_mode VARCHAR(24) NOT NULL DEFAULT 'FREE',
  currency CHAR(3) NOT NULL DEFAULT 'INR',
  confirmed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_price_snapshot_booking FOREIGN KEY (booking_id) REFERENCES bookings(id) ON DELETE CASCADE
);

ALTER TABLE bookings ADD COLUMN payment_verification VARCHAR(24) NULL;
