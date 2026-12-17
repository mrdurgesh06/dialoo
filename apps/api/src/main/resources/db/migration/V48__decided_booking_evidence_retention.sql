INSERT IGNORE INTO system_settings(setting_key,setting_value,value_type,description)
VALUES ('DECIDED_BOOKING_EVIDENCE_DAYS','0','NUMBER','Retention days for rejected, expired, superseded or withdrawn booking evidence. 0 keeps evidence indefinitely.');
