# Dialoo V2.3.0 — Release notes

**Status: release candidate.** Built, signed and verified locally. Not yet deployed to production and not tagged; see
`FINAL_RELEASE_READINESS_REPORT.md` for the remaining gates.

Dialoo stays **FREE** for customers and partners: no platform fee, booking fee, subscription collection or commission.
Paid revenue modes (SUBSCRIPTION_ONLY, HYBRID) remain architected but blocked until a verified payment gateway exists.
Cash/UPI paid directly to the partner is recorded as such and never shown as gateway-verified.

## What is new since V2.2

**Smart pricing (migrations V33–V50)**
- Four pricing types: fixed price, inspection quotation, hourly and per-unit, with partner rates per service.
- Immutable price snapshots on every booking; final bills computed from the snapshot.
- Inspection quotations the customer approves or rejects; inspection fee credited on approval.
- Additional work requests with customer approval/rejection and private evidence.
- Location price policies (area, city, district, state, global) with min/recommended/max partner rates.
- Configured booking tax and itemised receipts.

**Discovery and catalogue**
- Service-first discovery and partner comparison by bookable rate.
- Hindi names for categories, services and plans (V54), with an Admin editor that flags stale Hindi after an English rename.

**Notifications and performance**
- V55 notification indexes: unread counts and feeds stay fast on large inboxes.
- Discovery now reads location policies in one query instead of one per service.
- The API no longer boots Hibernate/JPA (it never used it): faster start-up and a smaller jar (162 → 133 MB).
- Website entry bundle split: 549 kB → 17 kB.

**Reliability and security**
- Unknown routes answer 404 and malformed input answers 400 (previously 500 with an error-level log).
- Dependencies upgraded to Spring Boot 3.5.16 and patched Tomcat, Jackson, Netty, Log4j, Azure and Firebase SDKs.
- JSON-only API (XML converter excluded); Commons Logging conflict removed.
- The Flutter app no longer defaults to the production API; release builds must target HTTPS and are signed with the release key, never the debug key.

**Mobile app (Flutter, `apps/Dialoo_App`)**
- Version 2.3.0 (build 230). Package `com.narayanix.dialoo`. Production API `https://dialoo.onrender.com/api/v1`.
- Now version-controlled in the main repository.

## Upgrade notes

- Back up the production database before the API deploy: it applies V33–V55 (see `ROLLBACK_GUIDE.md`).
- The new APK is signed with a new release key. Testers with the old debug build must **uninstall it first**.
- Firebase: add the SHA-1/SHA-256 of the new release certificate to the Firebase Android app and to the Google Maps
  Android key restriction, or push and maps will not work in the release build.
