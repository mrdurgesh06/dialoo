-- Multi-category, multi-service Dialoo Partners and partner-controlled pricing (marketplace update, phase 2).
-- Additive: nothing is deleted. providers.category_id stays and keeps meaning "primary category" for older clients.

-- A partner may work in several categories. Exactly the categories a partner applied with (or already offered
-- services in) are migrated; no skill is invented.
CREATE TABLE provider_categories (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  provider_id BIGINT NOT NULL,
  category_id BIGINT NOT NULL,
  is_primary BOOLEAN NOT NULL DEFAULT FALSE,
  status VARCHAR(12) NOT NULL DEFAULT 'ACTIVE',
  source VARCHAR(20) NOT NULL DEFAULT 'PARTNER',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_provider_category (provider_id, category_id),
  KEY idx_provider_category_lookup (category_id, status, provider_id),
  CONSTRAINT fk_pc_provider FOREIGN KEY (provider_id) REFERENCES providers(id),
  CONSTRAINT fk_pc_category FOREIGN KEY (category_id) REFERENCES categories(id),
  CONSTRAINT chk_pc_status CHECK (status IN ('ACTIVE','INACTIVE')),
  CONSTRAINT chk_pc_source CHECK (source IN ('PARTNER','ADMIN','LEGACY_PRIMARY','LEGACY_OFFER'))
);

INSERT INTO provider_categories(provider_id, category_id, is_primary, status, source)
SELECT id, category_id, TRUE, 'ACTIVE', 'LEGACY_PRIMARY' FROM providers;

-- Offers a partner already had in another category stay exactly as bookable as before; the source marks them for review.
INSERT IGNORE INTO provider_categories(provider_id, category_id, is_primary, status, source)
SELECT DISTINCT ps.provider_id, s.category_id, FALSE, 'ACTIVE', 'LEGACY_OFFER'
FROM provider_services ps JOIN services s ON s.id = ps.service_id;

-- Admin flag: a service whose partners must show a verified qualification before they can be booked.
ALTER TABLE services ADD COLUMN requires_qualification BOOLEAN NOT NULL DEFAULT FALSE;

-- Partner-controlled details of each offering. The billing basis (services.pricing_type) stays Admin-controlled;
-- the partner chooses a pricing model that fits it:
--   FIXED_PRICE -> FIXED | STARTING_FROM, HOURLY -> PER_HOUR, UNIT_BASED -> PER_UNIT,
--   INSPECTION_QUOTE -> INSPECTION | CUSTOM_QUOTE.
ALTER TABLE provider_services
  ADD COLUMN pricing_model VARCHAR(16) NULL,
  ADD COLUMN visit_charge DECIMAL(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN duration_minutes INT NULL,
  ADD COLUMN materials_included BOOLEAN NULL,
  ADD COLUMN notes VARCHAR(500) NULL,
  ADD COLUMN experience_years TINYINT NULL,
  ADD COLUMN available BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN qualification_status VARCHAR(16) NOT NULL DEFAULT 'NOT_REQUIRED',
  ADD COLUMN qualification_note VARCHAR(300) NULL,
  ADD COLUMN updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  ADD CONSTRAINT chk_ps_pricing_model CHECK (pricing_model IS NULL OR pricing_model IN ('FIXED','STARTING_FROM','PER_HOUR','PER_UNIT','INSPECTION','CUSTOM_QUOTE')),
  ADD CONSTRAINT chk_ps_visit_charge CHECK (visit_charge >= 0 AND visit_charge <= 100000),
  ADD CONSTRAINT chk_ps_duration CHECK (duration_minutes IS NULL OR (duration_minutes BETWEEN 5 AND 10080)),
  ADD CONSTRAINT chk_ps_experience CHECK (experience_years IS NULL OR (experience_years BETWEEN 0 AND 70)),
  ADD CONSTRAINT chk_ps_qualification CHECK (qualification_status IN ('NOT_REQUIRED','PENDING','VERIFIED','REJECTED'));

UPDATE provider_services ps JOIN services s ON s.id = ps.service_id
SET ps.pricing_model = CASE s.pricing_type
  WHEN 'HOURLY' THEN 'PER_HOUR' WHEN 'UNIT_BASED' THEN 'PER_UNIT' WHEN 'INSPECTION_QUOTE' THEN 'INSPECTION' ELSE 'FIXED' END;

-- What the customer agreed to stays on the booking even if the partner changes the offer later.
ALTER TABLE booking_price_snapshots
  ADD COLUMN pricing_model VARCHAR(16) NULL,
  ADD COLUMN partner_visit_charge DECIMAL(10,2) NULL;

-- Bookable = enabled and available offer, active service in an active category the partner works in, rate inside
-- the Admin bounds (or an approved exception), and a verified qualification where the service requires one.
CREATE OR REPLACE VIEW v_bookable_service_offers AS
SELECT ps.provider_id, ps.service_id, ps.price, ps.pricing_version, s.pricing_policy_version,
       COALESCE(ps.pricing_model, CASE s.pricing_type WHEN 'HOURLY' THEN 'PER_HOUR' WHEN 'UNIT_BASED' THEN 'PER_UNIT'
         WHEN 'INSPECTION_QUOTE' THEN 'INSPECTION' ELSE 'FIXED' END) AS pricing_model,
       ps.visit_charge
FROM provider_services ps
JOIN services s ON s.id=ps.service_id
JOIN categories c ON c.id=s.category_id
JOIN provider_categories pc ON pc.provider_id=ps.provider_id AND pc.category_id=s.category_id AND pc.status='ACTIVE'
WHERE ps.offer_enabled=TRUE AND ps.available=TRUE AND s.is_active=TRUE AND c.active=TRUE
  AND (s.requires_qualification=FALSE OR ps.qualification_status='VERIFIED')
  AND (
    ((s.min_partner_price IS NULL OR ps.price >= s.min_partner_price)
      AND (s.max_partner_price IS NULL OR ps.price <= s.max_partner_price))
    OR EXISTS (
      SELECT 1 FROM partner_price_exceptions e
      WHERE e.provider_id=ps.provider_id AND e.service_id=ps.service_id
        AND e.policy_version=s.pricing_policy_version AND e.proposed_price=ps.price
        AND e.status='APPROVED' AND e.location_policy_id IS NULL
    )
  );
