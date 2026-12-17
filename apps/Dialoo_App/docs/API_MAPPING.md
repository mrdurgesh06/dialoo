# API mapping (base /api/v1)
Auth: POST /auth/otp/send|verify, GET /auth/otp/config, POST /auth/login|register|refresh|password/forgot|password/reset, GET/PATCH /auth/me
Catalog: GET /categories, /categories/{slug}/services, /providers, /providers/{id}, /banners, /feature-flags
Addresses/geo: /addresses CRUD, /geo/reverse, /geo/serviceability, selected-location
Booking: POST /bookings, GET /bookings, GET /bookings/{id}, PATCH /bookings/{id}/status, POST /bookings/{id}/payment-received, /bookings/{id}/messages, reviews, favourites
Tracking: GET /bookings/{id}/tracking, POST .../tracking/arrive, presence, STOMP wss /ws/tracking
Partner: POST /providers/apply, GET/PATCH /provider/me, /provider/summary, /provider/bookings, PATCH /provider/availability, /provider/subscription, GET /subscription-plans
Notifications: GET /notifications, read, read-all, unread count
Extras: /emergencies, /rentals, /projects
(Exact request shapes are in each feature's *_data.dart repository.)
