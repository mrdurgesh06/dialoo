ALTER TABLE feature_media DROP CHECK chk_feature_media_parent;
ALTER TABLE feature_media
  MODIFY COLUMN purpose ENUM('PORTFOLIO','REVIEW','COMPLAINT','QUOTATION','ADDITIONAL_WORK') NOT NULL,
  ADD COLUMN quotation_id BIGINT NULL,
  ADD COLUMN additional_work_id BIGINT NULL,
  ADD CONSTRAINT fk_feature_media_quotation FOREIGN KEY(quotation_id) REFERENCES inspection_quotations(id),
  ADD CONSTRAINT fk_feature_media_work FOREIGN KEY(additional_work_id) REFERENCES booking_additional_work(id),
  ADD CONSTRAINT chk_feature_media_parent_v42 CHECK (
    (portfolio_id IS NULL OR purpose='PORTFOLIO') AND
    (review_id IS NULL OR purpose='REVIEW') AND
    (complaint_id IS NULL OR purpose='COMPLAINT') AND
    (quotation_id IS NULL OR purpose='QUOTATION') AND
    (additional_work_id IS NULL OR purpose='ADDITIONAL_WORK')
  ),
  ADD INDEX ix_feature_media_quotation(quotation_id,id),
  ADD INDEX ix_feature_media_work(additional_work_id,id);

ALTER TABLE feature_media
  ADD COLUMN draft_booking_id BIGINT NULL,
  ADD CONSTRAINT fk_media_draft_booking FOREIGN KEY(draft_booking_id) REFERENCES bookings(id);

INSERT IGNORE INTO system_settings(setting_key,setting_value,value_type,description)
VALUES ('BOOKING_ADJUSTMENT_PHOTO_LIMIT','5','NUMBER','Maximum photos per quotation or work adjustment (1 to 5)'),
       ('BOOKING_ADJUSTMENT_PHOTO_MB','5','NUMBER','Maximum MB per quotation or work adjustment photo (1 to 5)');
