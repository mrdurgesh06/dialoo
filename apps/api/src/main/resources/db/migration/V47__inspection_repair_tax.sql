ALTER TABLE inspection_quotations
  ADD COLUMN repair_tax DECIMAL(10,2) NULL;

ALTER TABLE inspection_quotation_items
  ADD COLUMN net_amount DECIMAL(10,2) NULL;
