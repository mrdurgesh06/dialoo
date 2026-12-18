ALTER TABLE booking_additional_work
  ADD COLUMN reduction_component VARCHAR(7) NULL,
  ADD CONSTRAINT chk_additional_work_reduction_component
    CHECK (reduction_component IS NULL OR (amount < 0 AND reduction_component IN ('SERVICE','TRAVEL')));
