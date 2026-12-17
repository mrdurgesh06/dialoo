# Local integration and staging

1. Use Java 21, Maven, isolated MySQL 8, Node 20+ and Flutter 3.47 or later. Install FFmpeg and ffprobe for the booking video and WebP features. See [local development](docs/LOCAL-DEVELOPMENT.md).
2. Apply V19–V30 and the repeatable reporting view on staging. Configure private Azure Blob Storage as described in [Azure setup](AZURE_BLOB_SETUP.md).
3. Verify private storage uploads before setting any photo policy to Required. Existing catalog entries default to optional. Test the server, web and app together against that staging API. Supply restricted Maps and Firebase client config using [Maps setup](docs/GOOGLE-MAPS-SETUP.md) and [push setup](docs/PUSH-NOTIFICATIONS.md).
4. Complete the [device checklist](DEVICE_TEST_CHECKLIST.md), then decide whether to build a release APK.
5. For rollback, restore the prior application source/build. The additive database columns and table can be retained while investigating. Take a database and blob inventory before any cleanup of newly uploaded data.

For mobile-number changes configure the server-side SMS sender and MSG91 OTP template. Run rollback and fresh/upgrade migration checks on a copy of the staging schema before producing any APK or deploying. Live services and device behavior require separate acceptance.

Before an authorized deployment, validate migration V31 on isolated MySQL using the previous schema and verify evidence retention holds and signed previews in staging.

Run the documented isolated V32 migration rehearsal and Admin media acceptance checks before an authorized release. The source ZIP excludes local environment files, signing keys, dependency caches and build outputs. Supply staging or production settings through the approved deployment environment.

## V2.3 checkpoint verification

Use isolated staging only for this checkpoint. Exercise V33 and legacy/current flows before any deployment decision. The updated clients can work with the old preview shape during a staged rollout. Only the updated backend returns and checks a signed quote. Restore authorized Firebase and Maps settings separately if testing mobile integrations. Production deployment and final Android artifacts require separate approval.

## V54 notes (2026-12-13)

* **Flyway:** V54 is the latest versioned migration. `R__reporting_views.sql` reads `categories.name_hi` (V54), so never deploy this build with `SPRING_FLYWAY_TARGET` below 54; Flyway always runs repeatables.
* **Backend runtime:** Spring Boot 3.5.16. Set `SERVER_ADDRESS` only when a non-default bind is needed. Production config is unchanged apart from that.
* **Flutter builds:** release builds need `--dart-define=APP_ENV=production` (uses `https://dialoo.onrender.com/api/v1`) or `--dart-define=API_BASE_URL=https://...`. Without one, the app shows a configuration error, and Gradle refuses the release task.
* **Signing:** put the existing Dialoo key in `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`; git-ignored). A release build without it fails unless `DIALOO_ALLOW_DEBUG_SIGNING=true` is set for a deliberate non-store build.
* **Web:** `npm run dev` binds 127.0.0.1 (`npm run dev:lan` for LAN devices). Check `apps/web/.env.production` before any build, because `vite build` embeds its `VITE_API_URL`.
