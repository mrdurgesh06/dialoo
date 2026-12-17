ALTER TABLE partner_price_exceptions
  ADD COLUMN location_policy_id BIGINT NULL,
  ADD COLUMN location_scope_key BIGINT GENERATED ALWAYS AS (COALESCE(location_policy_id,0)) STORED,
  DROP INDEX uq_price_exception,
  ADD UNIQUE KEY uq_price_exception_scope (provider_id,service_id,policy_version,proposed_price,location_scope_key),
  ADD CONSTRAINT fk_exception_location_policy FOREIGN KEY (location_policy_id) REFERENCES service_location_price_policies(id);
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
      AND e.status='APPROVED' AND e.location_policy_id IS NULL
  )
);
