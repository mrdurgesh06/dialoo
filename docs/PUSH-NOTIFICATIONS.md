# Push notifications, Active Booking card (phase 1 upgrade)

## What was added
- Backend: `V18` migration (device_tokens columns, `notifications.dedupe_key`, `notification_deliveries`), `FcmService` (Firebase Admin SDK, async, after-commit, retry, dead-token cleanup), `PushTemplates` (en/hi text, no codes/addresses), `DeviceController` (`POST /devices/push-token`, `POST /devices/push-token/remove`), `GET /bookings/active`, WebSocket user event on `/user/queue/bookings`.
- Flutter: `PushService`/`PushHost` (permission, channel, foreground display, token register/refresh/unregister, deep links after login), `ActiveBookingSection` on Home, en/hi strings.

## Setup
1. Firebase console: add Android app `com.narayanix.dialoo`, download `google-services.json` into `apps/Dialoo_App/android/app/`.
2. Firebase console > Service accounts > generate key. On Render set `FIREBASE_SERVICE_ACCOUNT_JSON` (raw or base64 JSON) or upload a secret file and set `FIREBASE_CREDENTIALS_PATH`. Never commit the key.
3. Deploy API (Flyway applies V18, additive). `cd apps/Dialoo_App && flutter pub get && flutter build apk --debug`.
4. Test on two phones: customer + partner; repeat in Hindi and English.

## Rollback
Remove the two FIREBASE_* variables (push turns off, everything else keeps working). V18 is additive and can stay.

## Not verified
Nothing here was compiled or run (no Flutter SDK, Maven or network in the authoring environment). Run `flutter analyze`, `flutter test`, `mvn test` first.
