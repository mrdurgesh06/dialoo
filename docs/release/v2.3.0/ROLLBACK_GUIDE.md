# Dialoo V2.3.0 — Rollback guide

V2.3.0 adds Flyway migrations **V33–V55** on top of V2.2 (V1–V32) and changes the repeatable view `R__reporting_views.sql`.
All of them are additive (new tables, columns, indexes and views); none drops or rewrites V2.2 data.

## Before any production migration (required)

1. **Take a backup of the production Azure MySQL database** and confirm it restores.
   - Azure Database for MySQL Flexible Server: Portal → server → *Backup and restore* → note the latest automatic backup time,
     and additionally take an on-demand backup (*Backup now*), or run a logical dump from a trusted machine:
     `mysqldump --single-transaction --routines --triggers --set-gtid-purged=OFF -h <server> -u <admin> -p <db> > dialoo_pre_v230.sql`
   - Restore-test the dump into a **separate** throw-away server or schema and run `SELECT MAX(version) FROM flyway_schema_history`;
     it must show `32`.
2. Record the current Render deploy (Render → dialoo-api → *Deploys*) so it can be redeployed in one click.
3. Rehearse the migration on that restored copy with the V2.3.0 API (`SPRING_FLYWAY_LOCATIONS=classpath:db/migration`).
   Locally, V1→V55 fresh, V52→V55, V53→V55 and V54→V55 upgrades are covered by `MigrationUpgradeMySqlTest` (passing).

## Rolling back the application only (preferred)

All V33–V55 changes are additive, so the V2.2 API (commit `8e2230c`) can run on a V55 schema:

- Flyway (10.x, Spring Boot 3.4/3.5) ignores applied migrations newer than the code by default (`ignoreMigrationPatterns=*:future`),
  so V2.2 starts without validation errors.
- V2.2 re-applies its own `R__reporting_views.sql` (different checksum). That older view does not read the V54 Hindi columns, so it works;
  redeploying V2.3.0 later re-applies the V2.3 view.
- Rollback = Render → dialoo-api → *Deploys* → redeploy the V2.2 deploy. Data written by V2.3 features (quotes, additional work,
  location policies, Hindi names) stays in the new tables and is simply unused by V2.2.
- **Do not** set `SPRING_FLYWAY_TARGET` below 54 on a V2.3.0 API: the V2.3 view needs the V54 columns.

This path was reasoned from Flyway defaults and the additive migrations; it has not been rehearsed against a production copy.
Rehearse it on the restored backup (step 3 above) before relying on it.

## Rolling back the database (last resort)

Only if data is damaged: put the API in maintenance (scale to 0 or suspend in Render), restore the pre-V2.3.0 backup to a
**new** server, point `DB_URL` at it, redeploy **V2.2** (commit `8e2230c`). Writes made after the backup are lost, so export
them first if needed. Never use Flyway `clean`, `repair` or `baseline` on production to hide a problem.

`apps/api/src/main/resources/db/rollback/` contains hand-written down scripts for some earlier migrations; they are not run by
Flyway and must be reviewed before any use.

## Mobile app

The V2.3.0 APK is signed with a **new** release key (no earlier release key existed). Android will not update the old
debug-signed V1.0.0 app in place: testers must uninstall it first. Keep `G:\Narayanix\Signing\dialoo\` backed up (two
offline copies); losing it means no further updates under the same signature. To roll back the app, reinstall the
previous APK (uninstall first if the signatures differ).

## Web

Render static site: *Deploys* → redeploy the previous deploy. The web build targets the API in `VITE_API_BASE_URL`; keep the API and web on matching versions.
