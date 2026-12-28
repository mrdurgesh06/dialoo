-- Manual rollback of V56. Take a backup first.
-- Preferred rollback is redeploying the previous API image: V56 is additive, so the old code runs on the new schema
-- (it ignores registration_status, so INCOMPLETE legacy accounts would regain full access).
-- Afterwards delete the V56 row from flyway_schema_history.
DROP TABLE IF EXISTS otp_widget_token_uses;
DROP TABLE IF EXISTS registration_sessions;
ALTER TABLE users DROP CHECK chk_users_registration_status;
ALTER TABLE users DROP COLUMN profile_completed_at, DROP COLUMN phone_verified_at, DROP COLUMN registration_status;
