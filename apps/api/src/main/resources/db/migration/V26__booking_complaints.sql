CREATE TABLE booking_complaints (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  ticket_number CHAR(30) CHARACTER SET ascii NOT NULL UNIQUE,
  booking_id BIGINT NOT NULL,
  reporter_id BIGINT NOT NULL,
  actor ENUM('CUSTOMER','PROVIDER') NOT NULL,
  category ENUM('SERVICE_QUALITY','PAYMENT','INCOMPLETE_WORK','EXTRA_CHARGES','BEHAVIOUR','DAMAGE','NO_SHOW','CANCELLATION','OTHER') NOT NULL,
  subject VARCHAR(160) NOT NULL,
  description VARCHAR(2000) NOT NULL,
  status ENUM('OPEN','UNDER_REVIEW','AWAITING_CUSTOMER','AWAITING_PARTNER','RESOLVED','CLOSED','REOPENED') NOT NULL DEFAULT 'OPEN',
  priority ENUM('LOW','NORMAL','HIGH','URGENT') NOT NULL DEFAULT 'NORMAL',
  assigned_admin_id BIGINT NULL,
  created_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  updated_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  CONSTRAINT fk_complaint_booking FOREIGN KEY (booking_id) REFERENCES bookings(id),
  CONSTRAINT fk_complaint_reporter FOREIGN KEY (reporter_id) REFERENCES users(id),
  CONSTRAINT fk_complaint_assign FOREIGN KEY (assigned_admin_id) REFERENCES users(id),
  INDEX idx_complaint_booking (booking_id, id),
  INDEX idx_complaint_triage (status, priority, updated_at),
  INDEX idx_complaint_assignment (assigned_admin_id, status)
);

CREATE TABLE complaint_timeline (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  complaint_id BIGINT NOT NULL,
  author_id BIGINT NOT NULL,
  author_side ENUM('CUSTOMER','PROVIDER','STAFF') NOT NULL,
  event_type ENUM('MESSAGE','STATUS') NOT NULL,
  note VARCHAR(2000) NULL,
  status VARCHAR(25) NULL,
  internal_note BOOLEAN NOT NULL DEFAULT FALSE,
  created_at DATETIME NOT NULL DEFAULT (UTC_TIMESTAMP()),
  CONSTRAINT fk_complaint_timeline FOREIGN KEY (complaint_id) REFERENCES booking_complaints(id),
  CONSTRAINT fk_complaint_author FOREIGN KEY (author_id) REFERENCES users(id),
  INDEX idx_dispute_timeline (complaint_id, internal_note, id)
);
