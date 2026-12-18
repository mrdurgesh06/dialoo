# V2.3 UI checkpoint

- Flutter Home places the active booking section immediately after promotional banners.
- React and Flutter retain the selected provider/service when confirming a quote. Place booking is disabled during quote refresh. Zero visit and tax rows are hidden.
- React and Flutter completion confirm the agreed amount using their existing English and Hindi controls.
- React Admin Settings shows gateway readiness and free mode. The existing admin section is English.

## V35 continuation

React and Flutter add service comparison and Partner price management. The Flutter button theme uses a compact visual minimum with padded touch targets. Partner booking contact actions sit side by side, chips have contrasting foregrounds, the timeline interprets legacy UTC strings consistently, and selected review stars use a gold accent.

## V36

Web and Flutter expose additional-work details from booking screens. Updated local media previews use localized Photo/Video labels in place of filenames. Flutter booking photos open in a swipeable full-screen page with pinch zoom and loading/error feedback. The Flutter startup screen uses one wordmark.

## V37

Updated offer, comparison, checkout and receipt views show hourly and per-unit rates with localized context. Customers may edit estimated duration or quantity before confirming the updated quote. Receipt details include the recorded billing basis where available.

## V38–V39

Both booking detail clients expose inspection quotations and explicit repair approval, including inspection-only completion after rejection. Checkout and comparison label inspection charges separately. Receipt views display inspection/itemized pricing and recorded payment method. The website can download a plain-text service receipt.

## V40

Flutter's Partner dashboard uses a grouped breakdown of booked, unpaid and recorded service earnings with pending-work metrics. Partner booking details place one applicable workflow action in a safe-area footer and secondary communication controls together. Customer Home keeps tracking below banners, with a smaller card and genuine feed-derived travel estimates. Flutter timeline connectors render continuously, with green completed steps and no repair stage for inspection-only closure. The website reuses its feature-media preview for booking evidence. The Android app can share a completed service receipt through the system share chooser.

## V43

Added Admin location policy and revenue proposal screens, Partner location-policy visibility, and bilingual checkout scope. Existing photo pickers and galleries now handle inspection and adjustment evidence. Reductions are requested in the existing adjustment form. Web completed receipts can be downloaded as printable HTML alongside the earlier text download.

V51 Revision 6 adds locale-selected Flutter fonts, canonical dashboard and live-tracking avatars, narrow-screen wrapping for web contact buttons, booking thumbnail retry, work-photo cancellation and video duration display.

V52 Revision 7 adds booking video posters, clearer evidence upload cancellation wording, and a narrow-screen booking card with distinct load failure and empty states.

V2.3 UI closure (2026-12-13): Partner profile service rows no longer overflow at 320 dp; the Partner job header wraps at large text; server error messages appear in Hindi for Hindi users (Flutter and web); OTP widget errors use app wording in Hindi; Partner subscription shows localized status and billing period; web `<html lang>` follows the chosen language (maps, place search, screen readers); web 404 page, coupon "OFF" and several screen-reader labels are bilingual.

## V54 Hindi catalogue names

Category, service and plan names (and category descriptions and plan features) now show in Hindi when the app is in Hindi and an Admin has entered Hindi text; otherwise the English name shows. Admin catalogue and plan editors have Hindi fields and show “No Hindi name” where one is missing. The web Partner plan card shows localized status, period, “Free” and the plan-change message.
