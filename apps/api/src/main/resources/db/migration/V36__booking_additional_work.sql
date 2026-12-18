CREATE TABLE booking_additional_work (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  booking_id BIGINT NOT NULL,
  requested_by BIGINT NOT NULL,
  request_key CHAR(36) NOT NULL,
  description VARCHAR(300) NOT NULL,
  reason VARCHAR(300) NOT NULL,
  status VARCHAR(12) NOT NULL DEFAULT 'PENDING',
  amount DECIMAL(10,2) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  decided_by BIGINT NULL,
  decided_at TIMESTAMP NULL,
  UNIQUE KEY uq_additional_work_request (booking_id, request_key),
  KEY ix_additional_work_status (booking_id, status),
  CONSTRAINT fk_additional_work_booking FOREIGN KEY (booking_id) REFERENCES bookings(id),
  CONSTRAINT fk_additional_work_partner FOREIGN KEY (requested_by) REFERENCES users(id),
  CONSTRAINT fk_additional_work_customer FOREIGN KEY (decided_by) REFERENCES users(id)
);

CREATE TABLE booking_additional_work_items (
  work_id BIGINT NOT NULL,
  line_no INT NOT NULL,
  kind VARCHAR(10) NOT NULL,
  description VARCHAR(150) NOT NULL,
  quantity DECIMAL(8,2) NOT NULL,
  unit_price DECIMAL(10,2) NOT NULL,
  amount DECIMAL(10,2) NOT NULL,
  PRIMARY KEY (work_id, line_no),
  CONSTRAINT fk_additional_work_items FOREIGN KEY (work_id) REFERENCES booking_additional_work(id)
);
