ALTER TABLE services DROP CHECK chk_service_pricing_type;
ALTER TABLE services
  ADD CONSTRAINT chk_service_pricing_type_v38 CHECK (pricing_type IN ('FIXED_PRICE','HOURLY','UNIT_BASED','INSPECTION_QUOTE')),
  ADD COLUMN inspection_fee_policy VARCHAR(20) NOT NULL DEFAULT 'SEPARATE',
  ADD COLUMN inspection_scope_en VARCHAR(500) NULL,
  ADD COLUMN inspection_scope_hi VARCHAR(500) NULL,
  ADD COLUMN inspection_excluded_en VARCHAR(500) NULL,
  ADD COLUMN inspection_excluded_hi VARCHAR(500) NULL;

ALTER TABLE booking_price_snapshots
  ADD COLUMN inspection_fee_policy VARCHAR(20) NULL,
  ADD COLUMN inspection_scope_en VARCHAR(500) NULL,
  ADD COLUMN inspection_scope_hi VARCHAR(500) NULL,
  ADD COLUMN inspection_excluded_en VARCHAR(500) NULL,
  ADD COLUMN inspection_excluded_hi VARCHAR(500) NULL;

ALTER TABLE bookings ADD COLUMN recorded_payment_method VARCHAR(20) NULL;

CREATE TABLE inspection_quotations (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  booking_id BIGINT NOT NULL,
  requested_by BIGINT NOT NULL,
  revision INT NOT NULL,
  status VARCHAR(12) NOT NULL,
  description VARCHAR(500) NOT NULL,
  duration_minutes INT NULL,
  labour DECIMAL(10,2) NOT NULL,
  materials DECIMAL(10,2) NOT NULL,
  discount DECIMAL(10,2) NOT NULL,
  fee_credit DECIMAL(10,2) NOT NULL,
  payable DECIMAL(10,2) NOT NULL,
  validity_hours SMALLINT NOT NULL,
  expires_at DATETIME NULL,
  created_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  submitted_at DATETIME NULL,
  decided_by BIGINT NULL,
  decided_at DATETIME NULL,
  CONSTRAINT fk_inspection_booking FOREIGN KEY (booking_id) REFERENCES bookings(id),
  CONSTRAINT fk_inspection_requester FOREIGN KEY (requested_by) REFERENCES users(id),
  CONSTRAINT fk_inspection_decider FOREIGN KEY (decided_by) REFERENCES users(id),
  CONSTRAINT chk_inspection_status CHECK (status IN ('DRAFT','SUBMITTED','APPROVED','REJECTED','EXPIRED','WITHDRAWN','SUPERSEDED')),
  UNIQUE KEY uq_inspection_revision (booking_id, revision),
  KEY ix_inspection_state (booking_id,status,expires_at)
);

CREATE TABLE inspection_quotation_items (
  quotation_id BIGINT NOT NULL,
  line_no INT NOT NULL,
  kind VARCHAR(10) NOT NULL,
  description VARCHAR(150) NOT NULL,
  unit_label VARCHAR(40) NOT NULL,
  quantity DECIMAL(8,2) NOT NULL,
  unit_price DECIMAL(10,2) NOT NULL,
  amount DECIMAL(10,2) NOT NULL,
  PRIMARY KEY (quotation_id,line_no),
  CONSTRAINT fk_inspection_quote_line FOREIGN KEY (quotation_id) REFERENCES inspection_quotations(id)
);
