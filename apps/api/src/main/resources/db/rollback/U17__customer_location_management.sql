-- Manual rollback of V17. Take a backup first; the new columns hold data that cannot be recreated.
-- Preferred rollback is redeploying the previous API image: V17 is additive, so the old code runs unchanged on the new schema.
-- Afterwards delete the V17 row from flyway_schema_history.
DROP TABLE IF EXISTS customer_selected_location;

ALTER TABLE bookings
  DROP COLUMN service_label, DROP COLUMN service_landmark, DROP COLUMN service_locality, DROP COLUMN service_city,
  DROP COLUMN service_district, DROP COLUMN service_state, DROP COLUMN service_pincode, DROP COLUMN partner_instructions,
  DROP COLUMN booked_for_other, DROP COLUMN source_address_id;

ALTER TABLE customer_addresses
  DROP INDEX uq_ca_one_default,
  DROP COLUMN default_owner_id,
  DROP COLUMN city, DROP COLUMN custom_label, DROP COLUMN contact_name, DROP COLUMN contact_phone,
  DROP COLUMN partner_instructions, DROP COLUMN needs_confirmation;
-- The repair of duplicate defaults (step 2) and the needs_confirmation marking (step 3) are data-only and are not reverted.
