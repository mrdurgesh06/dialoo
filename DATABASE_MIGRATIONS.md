# Database migrations

| Migration | Purpose |
| --- | --- |
| V19__booking_photo_drafts.sql | Adds private photo draft and booking associations, upload state, ownership, blob metadata, and expiry indexes. |
| V20__partner_avatar_selection.sql | Stores nullable built-in avatar indexes in the provider profile. Index 0 means an explicit default selection. |
| R__reporting_views.sql | Updates the repeatable provider view to return the selected avatar index in discovery responses. |

The previous versioned migrations V1–V18 remain as delivered. Run Flyway against an isolated copy of the database first, verify existing bookings, and use the existing database backup process before applying to production. The previous application version can generally coexist with the additive columns and table. A database rollback must account for any uploaded blob paths and new data.

| Migration | Purpose |
| --- | --- |
| V21__banner_presentation.sql | Stores presentation metadata and private artwork paths, with delayed deletion of retired images. |
| V22__booking_work_evidence.sql | Adds photo purpose, category requirements and service overrides. Existing photos default to booking attachments. Existing categories and services do not require evidence by default. |

| Migration | Purpose |
| --- | --- |
| V23__profile_media.sql | Private profile artwork, scoped avatar catalog and per-account/actor appearance selection. |
| V24__booking_attachment_limits.sql | Configurable booking attachment limits. Defaults are 5 images, 2 videos, 5/25 MB and 30 seconds. |
| V25__partner_business_hours.sql | Optional business-hours text for partner profiles. |
| V26__booking_complaints.sql | Complaint ticket, assignment and status tables with private timeline support. |

| Migration | Purpose |
| --- | --- |
| V27 | Partner portfolio and purpose-scoped draft media with foreign keys to portfolios, reviews and complaints. |
| V28 | Per-weekday partner hours and closed complaint evidence retention setting. |
| V29 | Mobile change challenges, phone-bound token generations and legacy-token fences. |
| V30 | Opt-in partner photo visibility and feature-media thumbnail metadata. |

V31 adds feature-media byte counts and a complaint evidence retention hold. Existing feature media may have no stored size. V1–V30 match the consolidated checkpoint byte-for-byte. V31 still requires an isolated MySQL migration run.

V32 creates `admin_media_metadata` for staff-managed labels, descriptions and notes. It preserves existing media ownership and relationship constraints. The V1–V31 byte comparison uses the supplied media and artwork checkpoint.

## V33 checkpoint

V33 creates `booking_price_snapshots` with a booking foreign key and adds a nullable booking payment verification field. Existing bookings retain their values and V33 does not fabricate historical snapshots. Rehearse in an isolated MySQL 8.4 database both from an empty schema and from a V32 copy containing representative historical bookings. Verify Flyway validation, two successful pricing scenarios, legacy rows and exact decimal totals.

MySQL DDL can commit independently. Take an isolated backup before rehearsal. If V33 fails partway, inspect Flyway history and DDL state and restore the rehearsed backup before rerunning. Keep the backup and old application version available together. Do not edit a versioned migration already applied to an environment.

## V34–V35 local rehearsal

V34 adds ranges, rate versions, and the bookable-offer view. V35 adds the exception request and review records. V1–V33 match the previous cumulative source ZIP byte-for-byte. The workspace has neither a MySQL server nor a Docker executable, so no migration was executed.

On a development machine with Docker and internet access approved for software dependencies, create disposable databases on localhost:

```sh
docker run --rm --name dialoo-mysql-check -p 127.0.0.1:33306:3306 -e MYSQL_ROOT_PASSWORD=dialoo_local_test_only -d mysql:8.4
docker exec -it dialoo-mysql-check mysql -uroot -p -e 'CREATE DATABASE dialoo_fresh; CREATE DATABASE dialoo_from32; CREATE DATABASE dialoo_from33;'
```

From `apps/api`, use Java 21 and Maven. Set the variables below in a development shell. Point only at the disposable databases.

```sh
export JWT_SECRET=dialoo-isolated-verification-only-change-me
export DB_USERNAME=root DB_PASSWORD=dialoo_local_test_only
export FLYWAY_EXTRA_LOCATION=classpath:db/none
export DB_URL='jdbc:mysql://127.0.0.1:33306/dialoo_fresh?allowPublicKeyRetrieval=true&sslMode=DISABLED'
mvn spring-boot:run
```

For the V32 and V33 upgrade rehearsals, change the database name to `dialoo_from32` or `dialoo_from33`, then use `SPRING_FLYWAY_TARGET=32 mvn spring-boot:run` or `SPRING_FLYWAY_TARGET=33 mvn spring-boot:run`. Stop the app after Flyway reaches the target, even if current application services require columns newer than the target. Seed representative bookings, offers and invoices and capture their values. Start again without the target override, then check Flyway history, that the earlier financial amounts match, that existing offers stay enabled by default, and that a pending exception does not grant booking access. Issue competing authorized decisions and confirm only one transition commits. Rehearse schema recovery using disposable backups.

## V36 rehearsal

V36 adds additional-work requests and immutable item rows. There is no historical backfill. Use the existing isolated MySQL procedure above targeting V32 or V35 before removing the target override to migrate to the latest version. For a fresh install, run without an override. Validate Flyway history and check that an original snapshot and a completed legacy invoice retain their prior amounts. For an in-progress booking with a snapshot, submit two requests and verify that rejection does not change the amount. Run two concurrent approval requests for the same revision, then run a completion and approval race; if approval commits first, the invoice must include it once. If completion commits first, the pending request must close without a charge. Confirm a Customer or Partner unaffiliated with the booking cannot list or change it.

## V37 rehearsal

Use the isolated Docker/MySQL setup described above. In addition to fresh install and V32-to-latest, create empty disposable databases `dialoo_from35` and `dialoo_from36`, set `DB_URL=jdbc:mysql://127.0.0.1:33306/<database>?allowPublicKeyRetrieval=true&sslMode=DISABLED`, and run `SPRING_FLYWAY_TARGET=35 mvn spring-boot:run` or `SPRING_FLYWAY_TARGET=36 mvn spring-boot:run`. Stop after migration to the target, seed representative historical rows, capture totals and snapshot values, then restart with `mvn spring-boot:run` without a target. Verify V37 preserves earlier rows, defaults old service policies to fixed, retains legacy null snapshot metadata, and stores hourly/unit basis for new bookings. Verify type changes hide existing offers and invalidate old checkout quotes. Run the V36 concurrency checks across booking completion and work decisions.

## V38–V39 rehearsal

Use the isolated MySQL 8.4 commands above and set the target to 37 for a V37 upgrade, then restart without the target. Confirm V1–V37 checksums and a fresh installation. For an inspection booking, exercise separate/credited fees, draft privacy, superseding, expiration, repeated and racing decisions, no repair before approval, and a rejected repair completed with a valid code. Confirm original snapshots remain immutable. Race completion with a metered adjustment approval on a V39 booking; only an approval committed first may affect the invoice. Verify older hourly snapshots are not assigned an invented increment.

## V40 rehearsal

V40 adds nullable exception decision reasons. It does not backfill existing decisions. On a disposable MySQL 8.4 server, create a separate database for each target (32, 35, 37 and 39) and for the fresh install. In `apps/api`, set `DB_URL` to each local database and run `SPRING_FLYWAY_TARGET=<version> mvn spring-boot:run` to stage older schemas; then remove the target and rerun `mvn spring-boot:run` to reach V40. For the fresh database run without a target. Use the environment variables and Docker command above. Verify Flyway success and immutable historical prices. Race two reviews for one pending exception and confirm one decision, one audit event and one Partner notification. Re-run V39 inspection, additional-work and completion race rehearsals. Location precedence testing awaits its implementation.

## V41–V43 rehearsal

On MySQL 8.4, use the disposable Docker configuration above. Create fresh databases for each rehearsal. For upgrades, point `DB_URL` at the rehearsal database and run `SPRING_FLYWAY_TARGET=32 mvn spring-boot:run`, `SPRING_FLYWAY_TARGET=39 mvn spring-boot:run`, or `SPRING_FLYWAY_TARGET=40 mvn spring-boot:run` as appropriate. Stop after migration to the target, seed representative rows, and rerun `mvn spring-boot:run` without an override. Run a fresh installation without a target. Compare invoice, snapshot and historical quote values. Verify scheduled policy precedence, pin changes and quote expiry; test money totals and duplicate/racing inspections, approvals, reductions and completions. Verify an expired unattached evidence draft is cleaned up, signed media is withheld from unrelated accounts, and approved evidence links cannot be discarded. Paid configuration versions are proposals only, even when their proposed start time passes.

## V44–V45 rehearsal

Use the disposable MySQL 8.4 setup above. For a fresh installation run mvn spring-boot:run from apps/api against an empty database. For upgrades create independent databases and run SPRING_FLYWAY_TARGET=32 mvn spring-boot:run, SPRING_FLYWAY_TARGET=39 mvn spring-boot:run, or SPRING_FLYWAY_TARGET=43 mvn spring-boot:run. Stop at the target, seed representative bookings, then restart without the target. Verify policy and eligibility expiry, signed quotes, immutable historical values, inclusive/exclusive arithmetic, and double-approval/completion races. Simulate failed Azure deletion and rehearse expired drafts, linked evidence and complaint holds using disposable storage only.

## V46 rehearsal

Use the disposable MySQL setup above. Run `SPRING_FLYWAY_TARGET=45 mvn spring-boot:run` in `apps/api` to stage a V45 database, then restart without the target. Repeat on fresh and staged V32, V39 and V43 databases. Verify that prior line amounts and totals remain unchanged and V46 net amounts are null for prior rows. Confirm that additional-work invoice labour and materials use recorded net amounts for new rows, and race approval against completion on independent connections.

## V47 rehearsal

Use the disposable MySQL setup above. Run `SPRING_FLYWAY_TARGET=46 mvn spring-boot:run` from `apps/api` to stage the V46 database and then restart without the target. Rehearse a fresh install and V32, V39 and V43 upgrades independently. Verify historical quotation prices and totals are unchanged and prior tax/net fields are null. On new eligible bookings compare inclusive and exclusive arithmetic, credits with and without coupons and travel, two concurrent approvals, rejection and inspection-only completion, then compare the finalized invoice to the approved quotations and booking totals.

## V48 rehearsal

On disposable MySQL 8.4 stage V47 with `SPRING_FLYWAY_TARGET=47 mvn spring-boot:run` from `apps/api`, then restart without the target. Verify the new setting defaults to 0. Test a positive retention value with old rejected, expired, superseded and withdrawn records. Repeat with approved records, pending approvals, active disputes, clean and held files, and failed blob deletion. Race attachment and complaint creation against the scheduled job using disposable storage.

## V49 rehearsal

Stage V48 in disposable MySQL with `SPRING_FLYWAY_TARGET=48 mvn spring-boot:run` from `apps/api`, then restart without the target. Confirm historical reductions keep null component values. Rehearse fresh installation and concurrent approvals for two reductions targeting one component and two travel requests exceeding the policy cap together. Check inclusive and exclusive invoice reconciliation, failed cross-account approval and duplicate decision idempotence.

## V50 rehearsal

Stage V49 against disposable MySQL with `SPRING_FLYWAY_TARGET=49 mvn spring-boot:run` from `apps/api`, then restart without the target. Check that old exceptions retain null location scope and new requests are unique per rate, pricing version and scope. Approve the same rate for one location and verify eligibility in that location only. Expire or supersede that policy and repeat discovery and signed checkout. Rehearse concurrent approval and evidence removal against the V48–V49 cases on disposable infrastructure.

## V51 rehearsal

Use disposable MySQL and Azure only. From apps/api stage V50 using `SPRING_FLYWAY_TARGET=50 mvn spring-boot:run` and then restart without the override. Simulate storage failure, verify audit and retry scheduling, then permit a successful retry after the timestamp. Confirm one removal count per asset, including partial thumbnail success, and verify held, approved and actively disputed assets survive. Use the V49 and V50 cases for financial races, invoice reconciliation, and scoped authorization.

## V52 booking posters

Stage V51 in disposable MySQL using `SPRING_FLYWAY_TARGET=51 mvn spring-boot:run` from apps/api, then remove the override and restart. Historical rows have a null poster path and zero poster bytes. Rehearse playback with and without new posters. In disposable private Azure storage verify associated poster and video access, expired draft deletion and storage accounting. No bulk update is required.

## V53 installation fencing and booking submission keys

V1–V52 remain byte-for-byte unchanged. V53 adds a push installation revision table, an optional installation link on device tokens, nullable booking submission digests with a customer-scoped unique key, and a singleton row to serialize inactive revenue schedule writes. Legacy rows are not backfilled. Apply V53 on a disposable fresh database and stage a separate V52-to-V53 upgrade. Compare historical monetary records and confirm legacy rows retain null links and hashes. See LOCAL_VERIFICATION_HANDOFF.md for the opt-in migration and race tests.

## V54 catalogue Hindi names

V1–V53 remain byte-for-byte unchanged. V54 adds nullable utf8mb4 columns: `categories.name_hi`, `categories.description_hi`, `services.name_hi`, `services.description_hi`, `subscription_plans.name_hi`, `subscription_plans.features_hi`. It then sets reviewed Hindi text only where the row still has the exact English text this project seeded and no Hindi value exists, so Admin-renamed rows are left blank for an Admin to fill. No English text, price, billing period, request limit or active flag changes (FREE revenue mode is untouched).

The repeatable `R__reporting_views.sql` adds `category_hi` to `v_provider_search` and therefore needs V54. Flyway applies repeatables after all versioned migrations, so an ordinary migrate is safe; never run this build with a Flyway target below 54. Rollback: the columns are additive and unused by older builds, so an older API build keeps working against a V54 schema (its own R__ will re-create the view without `category_hi` if deployed).

Rehearsal executed locally on a disposable MySQL 8.0.46 server: fresh V1→V54 and a V53→V54 upgrade with Admin-renamed rows (see `MigrationUpgradeMySqlTest`).

## Current state (2026-12-13)

Latest versioned migration: **V54**. V1–V54 are unchanged byte-for-byte, and no V55 was required by the final closure work. Verified by `mvn clean verify` (fresh V1→V54 and V52→V54 upgrade on MySQL 8.0.46) and by the API's own Flyway run on an empty schema (55 migrations including the repeatable, 31.6 s). The repeatable `R__reporting_views.sql` depends on V54 columns; see DEPLOYMENT_GUIDE.md.
