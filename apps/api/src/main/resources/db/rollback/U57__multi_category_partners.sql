-- Manual rollback of V57. Take a backup first; partner categories and offer details added after V57 are lost.
-- Preferred rollback is redeploying the previous API image (older code ignores the new table and columns,
-- but then only each partner's primary category is used). Afterwards delete the V57 row from flyway_schema_history.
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
ALTER TABLE booking_price_snapshots DROP COLUMN partner_visit_charge, DROP COLUMN pricing_model;
ALTER TABLE provider_services
  DROP CHECK chk_ps_pricing_model, DROP CHECK chk_ps_visit_charge, DROP CHECK chk_ps_duration,
  DROP CHECK chk_ps_experience, DROP CHECK chk_ps_qualification;
ALTER TABLE provider_services
  DROP COLUMN updated_at, DROP COLUMN qualification_note, DROP COLUMN qualification_status, DROP COLUMN available,
  DROP COLUMN experience_years, DROP COLUMN notes, DROP COLUMN materials_included, DROP COLUMN duration_minutes,
  DROP COLUMN visit_charge, DROP COLUMN pricing_model;
ALTER TABLE services DROP COLUMN requires_qualification;
DROP TABLE IF EXISTS provider_categories;
