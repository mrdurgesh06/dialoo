# V2.3 performance verification

Startup, OTP delivery, navigation, tracking, media and Azure MySQL baseline and post-change latencies were not measured. Run the device checklist in staging and record build mode, device, backend warm/cold state, sample count, median and p95. No device performance improvements are claimed.

## V35 startup source change

SharedPreferences restoration remains on the startup path. Optional foreground Firebase initialization is scheduled by the mounted PushHost after the first Flutter frame and memoized for the process. Existing background handler and authenticated registration behavior continue through PushHost. Startup latency, delivery latency and cold-start differences remain unmeasured. Include notification tap, background delivery and startup timing in device QA.

## V36

The splash removes one duplicate artwork element. No startup, OTP, media load or device performance measurements were made for V36.

## V40 startup and OTP

Flutter reads cached credentials exclusively from the existing secure store and still validates the account with the backend before rendering protected content. Concurrent token reads share one operation. Session loading transitions to the retry screen when credential reads or validation exceed their time budget. Home pull-to-refresh waits for categories and banners together. V40 did not introduce a persistent public catalog cache.

Web and mobile use separate 60-second in-memory OTP configuration caches. Concurrent configuration requests share one future. Web does not guess a fallback mode or automatically send a fresh OTP after a failed MSG91 retry. The widget script load has a deadline. Flutter blocks overlapping send/verify taps. No OTP values or credentials are added to logs.

No startup, latency or delivery timings were measured. In device acceptance record render time and authenticated Home separately; for OTP record app-to-config, MSG91 widget setup, send acknowledgement, SMS arrival and verification separately, and label Render cold and warm samples.

## V43

The Flutter service-category catalog can recover from a network failure using a bounded 24-hour public cache. Live availability, rates, quotes and authenticated data never use that fallback. Durable banner caching and startup, OTP, Render and telecom measurements remain pending.

## V45

Flutter caches public APP banner metadata for an offline fallback limited to five minutes. Cached records exclude signed URLs and image-only banners and respect promotion expiry. No app startup, Render, MSG91 or telecom timings were measured.

## V47 instrumentation

In a Flutter profile run, record a DevTools Performance timeline. Capture the first Flutter frame marker, session restoration, OTP submission flow and OTP verification flow. Markers contain durations or fixed labels only. The OTP flow spans combine local work, configuration and external calls and cannot isolate telecom delivery or Render wake-up. Run from a terminated app and from a warm foreground restore separately. Record request acknowledgement and SMS receipt independently. No latency measurement was performed in this workspace.

V48 Flutter profile traces add API duration grouped by HTTP method, OTP configuration retrieval and MSG91 initialization. No URLs, payloads, OTP codes or credentials are added to those traces. No new device latency measurements were taken. React durably caches bounded, expiring public category/service metadata after successful network responses for offline fallback.

V51 adds Flutter notification initialization timing, serialized unread refreshes and bounded web static artwork storage. Device latency and cache effectiveness have not been measured.

V51 client continuation adds Flutter timeline spans for FCM registration and tracking initialization. Web Home uses a five-minute public text projection while revalidating banners. No new latency measurements were collected.

V51 Revision 3 records a Flutter Home content-ready frame after the public categories and banners settle, which can include an error or fallback outcome. It does not measure cold/warm startup or distinguish cache from network completion. No performance targets were verified.

## Revision 11
Web tracking coalesces reads and refreshes on foreground return. Shared polling avoids overlapping executions. Web Performance measures separate configuration, acknowledgement and verification using fixed labels. Acknowledgement is not SMS delivery. Collect browser Performance and Flutter DevTools timelines alongside Render startup logs and MSG91/SMS timestamps on authorized test devices. No measured improvement is claimed.

## V52 Revision 12

Authenticated coalescing is limited to the current session generation. Tracking waits for the first authorized snapshot before mounting the map and refreshes on foreground return. Timing markers were preserved. No startup, GPS, notification or OTP timing measurements were collected. The open startup-stage, polling, image memory and query audit requirements remain open.

## V53 Revision 13

Quotation and additional-work history previously queried FeatureMedia once per revision. They now read the evidence in batches of up to 100 already authorized parent IDs. React Home skips periodic banner refresh while the document is hidden. Flutter unread refresh checks the account and role before writing a result. Existing Home content-ready, auth restoration, OTP and tracking markers remain. Start-up audit remains open for Flutter network-ready versus cache-ready timing, React Home rebooking and favourites provider fan-out, backend catalog query plans and tracking polling/render cost. No new latency benchmark was run and no speculative indexes were added.

## V54 final closure note (2026-12-13)

No new performance measurements were taken in this session, and no device numbers are claimed. No physical device was attached, and profile-mode runs are required. The N+1, duplicate-request and polling review (requirement 10) is still open. A local observation only: the API cold start on the developer machine with a fresh schema took about 72 s including Flyway (31.6 s for 55 migrations); this is not representative of Render.
