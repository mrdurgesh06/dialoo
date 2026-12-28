-- Manual rollback of V58. Unsubmitted onboarding drafts are lost. Afterwards delete the V58 row from flyway_schema_history.
ALTER TABLE provider_services DROP COLUMN qualification_reviewed_at, DROP COLUMN qualification_reviewed_by;
DROP TABLE IF EXISTS partner_onboarding_progress;
