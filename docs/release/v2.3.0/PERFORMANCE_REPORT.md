# Dialoo V2.3.0 — Performance report (measured)

All numbers below were measured on 2026-12-16 on the development PC (8 logical CPUs, 5.9 GB RAM, Windows 10, background
CPU load ≈ 50 % from other applications) against a **disposable** local MySQL 8.0.46 server. Nothing was load-tested
against production. Timings are client-side wall-clock times in milliseconds from Node `fetch` over loopback.

## Data volume

Fresh V1→V55 schema, real accounts created through the API (OTP dev mode), then bulk synthetic rows:

| Table | Rows |
| --- | ---: |
| users | 2,304 |
| approved partners | 301 |
| partner service rates | 1,767 |
| bookings | 20,007 |
| notifications (USER / PROVIDER / BROADCAST / ADMIN mix) | 306,109 |

The benchmark customer and partner each hold ≈3,000 notifications across all four audiences.

## API latency — one client (n = 40 per endpoint, after one warm-up)

| Endpoint | avg | median | p95 | max | Target |
| --- | ---: | ---: | ---: | ---: | --- |
| GET /health | 6.4 | 6.3 | 8.5 | 10.7 | public < 100–150 |
| GET /categories | 8.0 | 7.4 | 10.7 | 11.2 | public < 100–150 |
| GET /cities | 8.6 | 7.9 | 18.6 | 21.4 | public < 100–150 |
| GET /banners?platform=APP | 5.5 | 5.4 | 7.3 | 7.5 | public < 100–150 |
| GET /auth/otp/config (web) | 10.9 | 5.5 | 25.1 | 211.6 | public < 100–150 |
| GET /auth/otp/config (mobile) | 5.8 | 5.5 | 9.9 | 10.4 | public < 100–150 |
| GET /providers (category comparison) | 16.7 | 16.8 | 21.4 | 29.7 | discovery < 250 |
| GET /partners/nearby (customer) | 7.3 | 6.9 | 9.7 | 11.0 | discovery < 250 |
| GET /search/suggest | 10.8 | 10.7 | 17.3 | 17.7 | public < 100–150 |
| Customer GET /notifications | 17.9 | 17.3 | 22.8 | 23.2 | feed < 150 |
| Customer GET /notifications/unread-count | 8.4 | 8.4 | 9.7 | 10.3 | count < 100 |
| Customer GET /notifications?unreadOnly | 14.4 | 14.0 | 17.6 | 18.9 | feed < 150 |
| Customer GET /bookings | 5.1 | 5.0 | 5.7 | 6.1 | booking < 200 |
| Customer GET /bookings/active | 11.9 | 6.7 | 9.2 | 221.9 | booking < 200 |
| Customer GET /bookings/{id} | 21.9 | 11.5 | 20.8 | 420.5 | booking < 200 |
| Partner GET /notifications | 19.5 | 19.6 | 25.0 | 25.0 | feed < 150 |
| Partner GET /notifications/unread-count | 7.4 | 7.4 | 9.0 | 9.1 | count < 100 |
| Partner GET /provider/bookings | 10.3 | 9.9 | 15.8 | 17.8 | booking < 200 |
| Partner GET /provider/summary | 8.3 | 8.4 | 10.0 | 10.0 | booking < 200 |
| Partner GET /bookings/active | 10.3 | 9.4 | 15.4 | 19.4 | booking < 200 |

Single maxima above 200 ms (booking detail, active bookings, web OTP config) were isolated outliers (GC / other
processes); every p95 meets its target.

## API latency — 16 concurrent clients (n = 320 per endpoint)

6,400 requests, **0 errors** (all 200).

| Endpoint | avg | median | p95 | max |
| --- | ---: | ---: | ---: | ---: |
| /providers (category comparison) | 48.3 | 42.9 | 92.3 | 123.1 |
| Customer /notifications | 47.8 | 48.7 | 71.8 | 456.1 |
| Partner /notifications | 62.6 | 62.6 | 95.2 | 256.3 |
| Customer /notifications/unread-count | 18.5 | 17.4 | 30.6 | 40.3 |
| Customer /bookings/{id} | 19.4 | 19.1 | 27.3 | 37.3 |
| Partner /provider/bookings | 22.3 | 20.6 | 36.9 | 53.1 |
| /health | 27.3 | 23.9 | 58.3 | 83.0 |
| /categories | 30.9 | 29.5 | 52.7 | 71.1 |

Before the discovery fix below, /providers at 16 clients was avg 103.1 / p95 156.9 / max 240.8 ms.

## Fixes made in this pass

| Finding | Fix | Effect |
| --- | --- | --- |
| N+1: category discovery ran one location-policy query per service in the category (13 SQL statements per request for Electrician) | `PricingService.discoveryPolicies` reads all winning policies in one window-function query; MySQL test proves identical results for 54 scope/area/pin combinations | 13 → 3 statements; byte-identical response; avg 48.8 → 16.7 ms (1 client), 103 → 48 ms (16 clients) |
| Hibernate/JPA booted on every start although the API has no entities (all data access is JdbcTemplate) | `spring-boot-starter-data-jpa` → `spring-boot-starter-jdbc`; JPA config removed | warm start 84–97 s → 20.6–30.8 s on this loaded PC; jar 162 → 133 MB; less heap |

## SQL statements per request (N+1 check, MySQL general log)

| Request | Statements |
| --- | ---: |
| /providers?categorySlug=electrician | 3 (was 13) |
| /partners/nearby | 2 |
| /notifications | 4 |
| /bookings, /bookings/active, /provider/bookings, /provider/summary, /provider/me, /me/favourites | 3 each |
| /bookings/{id} | 5 |
| /bookings/{id}/history, /providers/{id} | 4 |
| /banners | 1 |
| /categories | 0 (cached) |

The counts include the per-request account/token-version check. None grows with result size.

## Notification correctness and isolation (306k-row table)

- Unread count and `latestId` returned by the API equal direct SQL for both accounts (customer 936 / 335976; partner 38 / 335977).
- Customer feed contains only USER and BROADCAST rows; partner feed only PROVIDER and BROADCAST (500 rows paged).
- A customer reading its own ADMIN- or PROVIDER-audience row, a partner's row or another user's row: 403 each.
- A customer marking another user's unread row as read: no effect (row stays unread).

## V55 index overhead

| Index | Size on 306k rows |
| --- | ---: |
| idx_notif_user_id_audience | 15.5 MB |
| idx_notif_unread_cover | 17.6 MB |

Bulk insert of 100,000 notifications, two rounds each: with V55 indexes 24.0 s / 16.5 s, without 25.8 s / 13.7 s, so
the overhead is within noise to about 20 % on bulk writes. Single notification inserts are unaffected in practice.

## Migration and start-up

| Measurement | Result |
| --- | --- |
| Fresh V1 → V55 (56 migrations incl. repeatable) | 1 min 59 s, then start 223.6 s (first ever start, cold disk) |
| V54 → V55 on populated benchmark copy | V55 in 0.48 s |
| Start, before JPA removal (warm) | 73.5 s, 83.9 s, 96.6 s (last one overlapped a bulk insert) |
| Start, after JPA removal (warm) | 20.6 s, 30.8 s |
| Memory after ≈13,000 requests (-Xmx768m) | working set 252 MB, private 360 MB, 63 threads |

**Target "local start-up under 15 s" is not met on this PC.** The earlier 14.0 s figure was taken under lower load; the
start-up time here is dominated by CPU contention (≈50 % used by other applications) and a slow disk. The JPA removal is
the one structural improvement found; Render runs on different hardware and must be measured after deployment.

## Not measured

- Flutter cold/warm start, screen navigation and memory on physical devices: see `PHYSICAL_DEVICE_TEST_REPORT.md`.
- OTP delivery time (needs MSG91 with a real phone; not exercised).
- Production latency (Render free plan sleeps after 15 minutes; a cold wake took 50–90 s on 2026-12-16).
