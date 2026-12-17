# Local end-to-end journeys (disposable stack only)

These scripts drive the real API over HTTP. `e2e.cjs` refuses any base URL other than `http://127.0.0.1:8080/api/v1`. Use them only with a **disposable** MySQL schema and synthetic phone numbers. Never point them at production.

Start the API with `SMS_PROVIDER=log`, `OTP_DEV_MODE=true` (dev OTPs come back in the response; nothing is sent), a random `JWT_SECRET`, `ADMIN_PHONE=9000000001` and an `ADMIN_PASSWORD` that is kept in a file outside the repository. Then run:

```powershell
$env:DIALOO_E2E_ADMIN_PASSWORD_FILE = '<path outside the repo>'
node setup.cjs              # pricing types on services 11/13/14/36, partner application
node approve-and-price.cjs  # admin approval + partner rates
node journey.cjs            # FIXED / HOURLY / UNIT / INSPECTION lifecycles + negative cases
node hindi_admin.cjs        # Admin Hindi catalogue behaviour
```

The scripts write `state.json`, `admin_session.json`, `user_sessions.json`, `journey_out.json` and `journey_results.json` to the current folder; these files hold short-lived local session tokens and are git-ignored. Run the scripts from a scratch folder, or delete those files afterwards. The OTP cooldown is a real security control, so a second sign-in seconds later returns 429. The cached sessions avoid this.
