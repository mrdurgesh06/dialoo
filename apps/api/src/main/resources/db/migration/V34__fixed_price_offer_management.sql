ALTER TABLE services
  ADD COLUMN min_partner_price DECIMAL(10,2) NULL,
  ADD COLUMN recommended_partner_price DECIMAL(10,2) NULL,
  ADD COLUMN max_partner_price DECIMAL(10,2) NULL,
  ADD COLUMN pricing_policy_version BIGINT NOT NULL DEFAULT 1,
  ADD CONSTRAINT chk_service_price_bounds CHECK (
    (min_partner_price IS NULL OR min_partner_price >= 0) AND
    (max_partner_price IS NULL OR max_partner_price >= 0) AND
    (recommended_partner_price IS NULL OR recommended_partner_price >= 0) AND
    (min_partner_price IS NULL OR max_partner_price IS NULL OR min_partner_price <= max_partner_price) AND
    (min_partner_price IS NULL OR recommended_partner_price IS NULL OR min_partner_price <= recommended_partner_price) AND
    (max_partner_price IS NULL OR recommended_partner_price IS NULL OR recommended_partner_price <= max_partner_price)
  );

ALTER TABLE provider_services
  ADD COLUMN offer_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN pricing_version BIGINT NOT NULL DEFAULT 1;

ALTER TABLE booking_price_snapshots
  ADD COLUMN offer_version BIGINT NULL,
  ADD COLUMN policy_version BIGINT NULL;

CREATE VIEW v_bookable_service_offers AS
SELECT ps.provider_id, ps.service_id, ps.price, ps.pricing_version, s.pricing_policy_version
FROM provider_services ps JOIN services s ON s.id=ps.service_id
WHERE ps.offer_enabled=TRUE AND s.is_active=TRUE
  AND (s.min_partner_price IS NULL OR ps.price >= s.min_partner_price)
  AND (s.max_partner_price IS NULL OR ps.price <= s.max_partner_price);
