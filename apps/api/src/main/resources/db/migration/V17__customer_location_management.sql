-- V17: Customer location management (unified service-location + address book + booking address snapshot).
-- Purely additive: no column or table is dropped, no existing row is deleted, no coordinate or address text is invented.
-- Google Maps Platform note: only customer-entered text, the customer's own confirmed pin and place_id are stored.
-- Google-derived display text (formatted addresses, locality names) is NOT persisted by this migration.

-- 1) Saved addresses: custom label, contact person, partner instructions, "please re-confirm" marker for legacy rows.
ALTER TABLE customer_addresses
  ADD COLUMN city VARCHAR(100) NULL,
  ADD COLUMN custom_label VARCHAR(40) NULL,
  ADD COLUMN contact_name VARCHAR(120) NULL,
  ADD COLUMN contact_phone VARCHAR(20) NULL,
  ADD COLUMN partner_instructions VARCHAR(300) NULL,
  ADD COLUMN needs_confirmation BOOLEAN NOT NULL DEFAULT FALSE;

-- 2) At most ONE default address per customer, enforced by the database (same technique as uq_session_one_active in V16).
--    First repair any customer who already has several defaults (older code cleared and set in two separate statements):
--    the most recently created default is kept, the rest are un-defaulted. Nothing else about those rows changes.
UPDATE customer_addresses a
  JOIN (SELECT user_id, MAX(id) AS keep_id FROM customer_addresses WHERE is_default = TRUE AND deleted_at IS NULL GROUP BY user_id) k
    ON k.user_id = a.user_id
   SET a.is_default = FALSE
 WHERE a.is_default = TRUE AND a.deleted_at IS NULL AND a.id <> k.keep_id;
UPDATE customer_addresses SET is_default = FALSE WHERE deleted_at IS NOT NULL AND is_default = TRUE;

ALTER TABLE customer_addresses
  ADD COLUMN default_owner_id BIGINT GENERATED ALWAYS AS (IF(is_default = TRUE AND deleted_at IS NULL, user_id, NULL)) STORED,
  ADD UNIQUE KEY uq_ca_one_default (default_owner_id);

-- 3) Legacy addresses that have no map pin cannot be used as an exact destination: ask the customer to confirm them on the map
--    the next time they are used. Coordinates are never guessed.
UPDATE customer_addresses SET needs_confirmation = TRUE WHERE deleted_at IS NULL AND (latitude IS NULL OR longitude IS NULL);

-- 4) Booking destination snapshot. bookings already holds service_address, latitude, longitude (= the partner's destination),
--    contact_name and contact_phone. These columns add the rest of the confirmed snapshot so that later edits or deletion of a saved
--    address can never change what the partner was sent to. source_address_id is informational only (deliberately no foreign key).
ALTER TABLE bookings
  ADD COLUMN service_label VARCHAR(40) NULL,
  ADD COLUMN service_landmark VARCHAR(120) NULL,
  ADD COLUMN service_locality VARCHAR(120) NULL,
  ADD COLUMN service_city VARCHAR(100) NULL,
  ADD COLUMN service_district VARCHAR(80) NULL,
  ADD COLUMN service_state VARCHAR(80) NULL,
  ADD COLUMN service_pincode VARCHAR(10) NULL,
  ADD COLUMN partner_instructions VARCHAR(300) NULL,
  ADD COLUMN booked_for_other BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN source_address_id BIGINT NULL;

-- 5) The customer's confirmed service location (what they browse and book around), one row per customer.
--    Stores the customer's own chosen coordinates and ids only; the readable address is re-derived (or read from the saved address).
CREATE TABLE customer_selected_location (
  user_id BIGINT NOT NULL PRIMARY KEY,
  latitude DECIMAL(9,6) NOT NULL,
  longitude DECIMAL(9,6) NOT NULL,
  precision_level VARCHAR(8) NOT NULL DEFAULT 'PIN',      -- PIN (exact pin) | AREA (city / locality level)
  source VARCHAR(10) NOT NULL DEFAULT 'MAP',               -- SAVED | GPS | SEARCH | MAP | CITY
  saved_address_id BIGINT NULL,
  city_id BIGINT NULL,
  place_id VARCHAR(255) NULL,
  label VARCHAR(40) NULL,                                  -- customer-entered label only (Home / Office / custom)
  updated_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  CONSTRAINT fk_csl_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_csl_city FOREIGN KEY (city_id) REFERENCES cities(id) ON DELETE SET NULL
);
