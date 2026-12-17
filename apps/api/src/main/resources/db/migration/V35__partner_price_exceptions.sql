CREATE TABLE partner_price_exceptions (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  provider_id BIGINT NOT NULL,
  service_id BIGINT NOT NULL,
  policy_version BIGINT NOT NULL,
  proposed_price DECIMAL(10,2) NOT NULL,
  reason VARCHAR(500) NOT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'PENDING',
  requested_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  reviewed_at TIMESTAMP NULL,
  reviewed_by BIGINT NULL,
  CONSTRAINT fk_price_exception_provider FOREIGN KEY (provider_id) REFERENCES providers(id),
  CONSTRAINT fk_price_exception_service FOREIGN KEY (service_id) REFERENCES services(id),
  CONSTRAINT fk_price_exception_reviewer FOREIGN KEY (reviewed_by) REFERENCES users(id),
  CONSTRAINT chk_price_exception_status CHECK (status IN ('PENDING','APPROVED','REJECTED')),
  CONSTRAINT chk_price_exception_rate CHECK (proposed_price >= 0),
  UNIQUE KEY uq_price_exception (provider_id, service_id, policy_version, proposed_price),
  KEY ix_price_exception_review (status, requested_at, id)
);

CREATE OR REPLACE VIEW v_bookable_service_offers AS
SELECT ps.provider_id, ps.service_id, ps.price, ps.pricing_version, s.pricing_policy_version
FROM provider_services ps JOIN services s ON s.id=ps.service_id
WHERE ps.offer_enabled=TRUE AND s.is_active=TRUE AND (
  ((s.min_partner_price IS NULL OR ps.price >= s.min_partner_price)
    AND (s.max_partner_price IS NULL OR ps.price <= s.max_partner_price))
  OR EXISTS (
    SELECT 1 FROM partner_price_exceptions e
    WHERE e.provider_id=ps.provider_id AND e.service_id=ps.service_id
      AND e.policy_version=s.pricing_policy_version AND e.proposed_price=ps.price
      AND e.status='APPROVED'
  )
);
