# Windows verification handoff

Use an isolated PowerShell session. Keep production configuration, devices, signing keys and accounts out of this rehearsal.

## Extract and check tools

```powershell
$zip = Join-Path $env:USERPROFILE 'Downloads\Dialoo_V2_3_INCOMPLETE_Checkpoint_V53_Revision13_Functional_Source_Open.zip'
$expected = '<Revision 13 SHA-256 from delivery>'
if ((Get-FileHash -Algorithm SHA256 $zip).Hash -ne $expected) { throw 'Archive hash mismatch' }
$workspace = Join-Path $env:TEMP ('dialoo-r13-' + [guid]::NewGuid().ToString('N'))
Expand-Archive -LiteralPath $zip -DestinationPath $workspace
Set-Location (Join-Path $workspace 'Dialoo_V2_3_Checkpoint')
$repo = (Get-Location).Path
java -version
mvn -version
node -v
npm -v
flutter --version
flutter doctor -v
docker version
adb version
```

Use Java 21, a current Maven 3.9 release, Node 20 or later, and the Flutter version compatible with the SDK constraints in pubspec.yaml.

## Disposable database, integration tests and audit

```powershell
$env:DB_USERNAME = 'root'
$env:DB_PASSWORD = '<random disposable MySQL password>'
$env:JWT_SECRET = '<random test-only secret, at least 32 bytes>'
$env:FLYWAY_EXTRA_LOCATION = 'classpath:db/none'
$env:FRONTEND_ORIGIN = 'http://localhost:5173'
$env:SMS_PROVIDER = 'log'
$env:OTP_DEV_MODE = 'false'
docker run --rm --name dialoo-r13-mysql -p 127.0.0.1:33306:3306 -e "MYSQL_ROOT_PASSWORD=$env:DB_PASSWORD" -d mysql:8.4
docker exec -e "MYSQL_PWD=$env:DB_PASSWORD" dialoo-r13-mysql mysql -uroot -e 'CREATE DATABASE dialoo_r13_test; CREATE DATABASE dialoo_r13_fresh; CREATE DATABASE dialoo_r13_upgrade;'
$env:DIALOO_TEST_MYSQL_URL = 'jdbc:mysql://127.0.0.1:33306/dialoo_r13_test'
$env:DIALOO_TEST_MYSQL_USER = $env:DB_USERNAME
$env:DIALOO_TEST_MYSQL_PASSWORD = $env:DB_PASSWORD
Push-Location "$repo/apps/api"
mvn clean verify
mvn '-Dtest=Revision13MySqlTest,StompSubscriptionTest,PushAuthorizationTest' test
mvn org.owasp:dependency-check-maven:check
Pop-Location
```

Wait for MySQL to report readiness before the create-schema command. The Java test uses migrations and independent database transactions, never a Firebase project. It covers stale account and role writes, duplicates, token rotation, concurrent removal, concurrent keyed booking creation at the controller boundary, OTP consumption, and inactive revenue overlap. It uses a stub booking service for the booking transaction and does not show whole-stack invoice, quotation, or evidence race behavior.

Run the fresh API using an empty disposable database. For upgrades, stage the independent schema at V52 first. Stop the staged API once Flyway reaches V52. A current service can fail against the older schema after migration. Seed representative data before restarting at V53. Repeat as needed for older targets described in DATABASE_MIGRATIONS.md.

```powershell
Set-Location "$repo/apps/api"
$env:DB_URL = 'jdbc:mysql://127.0.0.1:33306/dialoo_r13_upgrade?allowPublicKeyRetrieval=true&sslMode=DISABLED'
$env:SPRING_FLYWAY_TARGET = '52'
mvn spring-boot:run
# After stopping the staged process
Remove-Item Env:SPRING_FLYWAY_TARGET
mvn spring-boot:run
# For a separate fresh rehearsal, stop the app and then run
$env:DB_URL = 'jdbc:mysql://127.0.0.1:33306/dialoo_r13_fresh?allowPublicKeyRetrieval=true&sslMode=DISABLED'
mvn spring-boot:run
```

For staged finance cases, follow the V36 and V47–V52 scenarios in DATABASE_MIGRATIONS.md. Race the two requests from independent sessions and reconcile the committed totals, tax, items and invoice count. Full automated quotation, reduction, completion and dispute-race fixtures still need implementation.

## React, Flutter, media and device checks

```powershell
Push-Location "$repo/apps/web"
npm ci
npm test
npm run test:ui
npm run build
npm audit
$env:VITE_API_BASE_URL = 'http://localhost:8080/api/v1'
npm run dev
Pop-Location
Push-Location "$repo/apps/Dialoo_App"
flutter pub get
flutter analyze
flutter test
flutter pub outdated
osv-scanner scan source --lockfile=pubspec.lock
flutter devices
adb devices
adb reverse tcp:8080 tcp:8080
flutter run -d '<test device ID>' --dart-define=API_BASE_URL=http://127.0.0.1:8080/api/v1
Pop-Location
```

In a separate PowerShell session set the same disposable DB variables before starting the API. To verify private media, set `$env:AZURE_STORAGE_CONNECTION_STRING = '<disposable storage connection string>'` and `$env:AZURE_STORAGE_CONTAINER_NAME = '<disposable container>'`. Verify signed link expiry, renewal and denial, poster deletion, accounting, active holds and cleanup retries with test data.

For actual device delivery, use a disposable Firebase project and a dedicated test app installation. Supply `$env:FIREBASE_CREDENTIALS_PATH = '<path outside workspace to disposable service account JSON>'` and place that project's test `google-services.json` in `apps/Dialoo_App/android/app` locally. Limit delivery to test devices. Start the server with V53 before using the revised Flutter client. Follow DEVICE_TEST_CHECKLIST.md for role swaps, background taps, foreground detail and unread counts. Never reuse production Firebase configuration.

On Vivo and Samsung, verify Android Print Receipt / Save as PDF from an authorized completed booking, including totals in the saved PDF and permission denial with another account. In Flutter DevTools record time to first frame and first usable Home on cold and warm runs separately. Collect OTP acknowledgement and verification timings from the client trace and SMS arrival time separately from device timestamps on an authorized test account. Review responsive, bilingual and artwork requirements from LOCAL_UI_CLOSURE_CHECKLIST.md, CUSTOMER_UI_CLOSURE.md and MEDIA_AND_UI_AUDIT.md. Device checks and latency measurements have not run in this checkpoint.

## Without Docker (used on 2026-12-13)

A separate throwaway MySQL server can be started from the installed MySQL 8.0 binaries, without touching the MySQL80 service:

```powershell
$data = 'G:\Narayanix\Backups\mysql_r13_disposable\data'
& 'C:\Program Files\MySQL\MySQL Server 8.0\bin\mysqld.exe' --no-defaults --initialize-insecure --datadir=$data
& 'C:\Program Files\MySQL\MySQL Server 8.0\bin\mysqld.exe' --no-defaults --datadir=$data --port=33306 --bind-address=127.0.0.1 --mysqlx=OFF --innodb-buffer-pool-size=128M
# then set a random root password and CREATE DATABASE dialoo_r13_test, as above
$env:BOOKING_FFMPEG  = 'G:\Tools\FFmpeg\ffmpeg-9.1-essentials_build\bin\ffmpeg.exe'
$env:BOOKING_FFPROBE = 'G:\Tools\FFmpeg\ffmpeg-9.1-essentials_build\bin\ffprobe.exe'
$env:DIALOO_FLUTTER_APP = 'G:\Narayanix\Dialoo_App'
```

`MigrationUpgradeMySqlTest` creates and drops its own `dialoo_r13_<purpose>_<random>` schemas on that server.
