# Incomplete / blocked / unverified

| Item | Reason |
|---|---|
| Push notifications (FCM) | Backend has no device-token endpoint or push sender. Fallback: unread-badge polling every 45s while app is foreground. |
| Paid subscription payment | Backend has no payment-gateway integration; app shows the server's PAYMENT_PENDING message. |
| MSG91 widget OTP | `sendotp_flutter_sdk` API names unverified (no pub.dev access). Local-OTP mode uses plain REST. Verify `Msg91OtpWidgetGateway`. |
| Compile / analyze / test / APK build | NOT run — no Flutter SDK in authoring environment. |
| android/ and ios/ folders | Generated locally via `setup.sh` (overlay provided). |
| Launcher icon / splash | Use assets/images/icon-*.png with flutter_launcher_icons locally. |
| Forward geocoding | Backend has none; device geocoder (`geocoding`) used for address search. |
| Admin dashboard | Out of scope (web only). |
| Chat/notifications real-time | REST polling; backend exposes no chat socket. |
| Backend changes | None made. |
