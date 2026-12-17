CREATE TABLE service_location_price_policies (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  service_id BIGINT NOT NULL,
  scope VARCHAR(12) NOT NULL,
  anchor_city_id BIGINT NULL,
  center_lat DECIMAL(9,6) NULL,
  center_lng DECIMAL(9,6) NULL,
  radius_km DECIMAL(6,2) NULL,
  minimum_rate DECIMAL(10,2) NULL,
  recommended_rate DECIMAL(10,2) NULL,
  maximum_rate DECIMAL(10,2) NULL,
  travel_charge DECIMAL(10,2) NOT NULL DEFAULT 0,
  materials_included BOOLEAN NOT NULL DEFAULT FALSE,
  included_en VARCHAR(500) NULL, included_hi VARCHAR(500) NULL,
  excluded_en VARCHAR(500) NULL, excluded_hi VARCHAR(500) NULL,
  effective_from DATETIME NOT NULL,
  effective_until DATETIME NULL,
  created_by BIGINT NOT NULL,
  created_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  CONSTRAINT fk_location_policy_service FOREIGN KEY(service_id) REFERENCES services(id),
  CONSTRAINT fk_location_policy_city FOREIGN KEY(anchor_city_id) REFERENCES cities(id),
  CONSTRAINT fk_location_policy_actor FOREIGN KEY(created_by) REFERENCES users(id),
  CONSTRAINT chk_location_policy_dates CHECK(effective_until IS NULL OR effective_until>effective_from),
  INDEX ix_location_policy_service (service_id,effective_from)
);

ALTER TABLE booking_price_snapshots
  ADD COLUMN location_policy_id BIGINT NULL,
  ADD COLUMN policy_city_id BIGINT NULL,
  ADD CONSTRAINT fk_snapshot_location_policy FOREIGN KEY(location_policy_id) REFERENCES service_location_price_policies(id);
