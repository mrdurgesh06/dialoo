CREATE TABLE partner_weekly_schedule (
  provider_id BIGINT NOT NULL,
  weekday TINYINT NOT NULL,
  opens_at TIME NULL,
  closes_at TIME NULL,
  PRIMARY KEY (provider_id, weekday),
  CONSTRAINT fk_schedule_provider FOREIGN KEY (provider_id) REFERENCES providers(id),
  CONSTRAINT chk_schedule_day CHECK (weekday BETWEEN 1 AND 7),
  CONSTRAINT chk_schedule_times CHECK (
    (opens_at IS NULL AND closes_at IS NULL)
    OR (opens_at IS NOT NULL AND closes_at IS NOT NULL AND opens_at<closes_at)
  )
);

INSERT IGNORE INTO system_settings(setting_key,setting_value,value_type,description)
VALUES ('CLOSED_COMPLAINT_EVIDENCE_DAYS','0','NUMBER','Days to retain evidence after complaint closure (0 retains indefinitely)');
