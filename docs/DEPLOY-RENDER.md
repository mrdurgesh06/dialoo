# Dialoo ko Render par deploy karna (API + website, database = Azure MySQL)

> Ye guide **testing / demo** ke liye hai (Render free plan). Real users ke liye neeche "Production checklist" dekhein.
> Apna password/ID kisi ko (mujhe/Claude ko bhi) mat dein. Sab kuch aap apne browser me apne account se karenge.

## Kya deploy hota hai
| Service | Kya hai | Kahan se banta hai |
|---|---|---|
| `dialoo-api` | Spring Boot API (Docker) | `apps/api` |
| `dialoo-web` | React website + `/admin` (static site) | `apps/web` |
| Database | **Azure MySQL 8** (Render par MySQL nahi milta) | aapka Azure server |

Dono Render services ek hi file se banti hain: repo ke root ki `render.yaml`.

## Free plan ke limits
- Free web service **15 minute idle par so jati hai**; agla pehla request ~1 minute leta hai. RAM 512 MB.
- Free instance sirf testing ke liye hai. Plans/terms badalte rehte hain, signup se pehle Render ka current pricing page dekh lein.

## Step 0 — Pehle Azure DB ka password badlein (zaroori)
Purane zip ke `application.yml` me DB ka asli password likha tha. Wo ab code se hata diya gaya hai, lekin jisne bhi wo zip dekha ho uske paas password hai. Azure Portal → aapka MySQL server → **Reset password** se naya password banayein aur sirf Render ke Environment me daalein, code/chat me kahin nahi.

## Step 1 — Code GitHub par daalein
```powershell
cd C:\dialoo
git init
git add .
git commit -m "Dialoo: monorepo structure + Render deploy"
git branch -M main
git remote add origin https://github.com/<aapka-username>/dialoo.git
git push -u origin main
```
Repo **Private** rakhein. `.gitignore` me `.env*`, `node_modules`, `dist`, `*.jks` pehle se hain. Push se pehle `git status` me koi `.env` / password wali file na dikhe.

## Step 2 — Azure MySQL tayyar karein
1. Database bana lein (agar nahi hai): `CREATE DATABASE dialoodb CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;`
2. **Firewall**: Azure Portal → MySQL server → *Networking* → Render ke **outbound IP addresses** allow karein (Render dashboard me `dialoo-api` service ke *Connect → Outbound* section me dikhte hain). Sirf testing ke liye temporarily poori range khol sakte hain, par test ke baad band karein.
3. SSL on rehta hai (`sslMode=REQUIRED`). `DB_URL` aisa hoga:
```
jdbc:mysql://<server>.mysql.database.azure.com:3306/dialoodb?sslMode=REQUIRED&serverTimezone=UTC&characterEncoding=UTF-8
```
`DB_USERNAME` / `DB_PASSWORD` Azure me jo user banaya hai wahi.

### Demo data (`FLYWAY_EXTRA_LOCATION`) — DB ke hisaab se chunein
| Aapka Azure DB | Value |
|---|---|
| **Naya / khali** database (demo providers chahiye) | `classpath:db/demo` (render.yaml me default) |
| **Purana, pehle se migrate** hua, aur usme demo data **laga hua hai** | `classpath:db/demo` ya `classpath:db/none` dono chalenge |
| **Purana, migrate hua par demo data nahi laga** / real data hai | `classpath:db/none` (warna Flyway "migration ignored / not applied" error de sakta hai aur demo providers real data me mil jayenge) |

## Step 3 — Render par Blueprint se deploy
1. render.com → GitHub se login → **New → Blueprint** → apni `dialoo` repo chunein. Render `render.yaml` padh kar `dialoo-api` aur `dialoo-web` banayega.
2. Form me ye bharein:
   - `DB_URL`, `DB_USERNAME`, `DB_PASSWORD` — Step 2 se.
   - `ADMIN_PHONE` — aapka 10-digit mobile. `ADMIN_PASSWORD` — **naya, 12+ characters**, kahin aur use na hua ho.
   - `GEO_USER_AGENT` — `Dialoo/5.0 (aapka-email@example.com)`.
   - `FRONTEND_ORIGIN` aur `VITE_API_BASE_URL` abhi khali chhod dein.
3. Pehla build 5–10 minute leta hai. Ban jaye to dono URL note karein:
   - API: `https://dialoo-api-xxxx.onrender.com`
   - Website: `https://dialoo-web-xxxx.onrender.com`
4. **dialoo-api → Environment**: `FRONTEND_ORIGIN` = website URL (bina `/` ke). Save → redeploy.
5. **dialoo-web → Environment**: `VITE_API_BASE_URL` = `https://dialoo-api-xxxx.onrender.com/api/v1` → *Manual Deploy → Clear build cache & deploy* (API address build ke time chahiye).

## Step 4 — Check karein
1. `https://<api>.onrender.com/api/v1/health` → `{"status":"UP"...}` (pehli baar ~1 minute).
2. Website kholein → login → OTP screen par dev OTP dikhega.
3. Admin: `https://<website>.onrender.com/admin` → `ADMIN_PHONE` + `ADMIN_PASSWORD` → OTP.
4. Pura flow: `LOCAL-DEVELOPMENT.md` ka Step 5.
5. API logs me ye lines dikhni chahiye: `Successfully validated ... migrations` aur `Started DialooApplication`.

## ⚠️ Security (public link par)
`OTP_DEV_MODE=true` me OTP screen par dikhta hai, yaani link jisse mile wo **kisi bhi mobile number se login** kar sakta hai. Link sirf apne logon ko dein aur testing ke baad service **Suspend** kar dein. Admin ko abhi bhi password + OTP chahiye, isliye `ADMIN_PASSWORD` mazboot rakhein.

## Production checklist (real users se pehle)
- [ ] Render plan `free` → `starter` (sleep band, zyada RAM)
- [ ] `OTP_DEV_MODE=false`, `MSG91_WEB_WIDGET_ID` + `MSG91_WEB_TOKEN_AUTH` + `MSG91_MOBILE_WIDGET_ID` + `MSG91_MOBILE_TOKEN_AUTH` + `MSG91_AUTH_KEY` (customer login), admin OTP ke liye `SMS_PROVIDER`
- [ ] `FLYWAY_EXTRA_LOCATION=classpath:db/none` (demo providers nahi)
- [ ] Custom domain (API + website), `FRONTEND_ORIGIN` me wahi domain
- [ ] Azure MySQL: automated backups on, firewall sirf Render IPs ke liye
- [ ] Google Maps billing alert + daily quota set kiya (`docs/GOOGLE-MAPS-SETUP.md`)
- [ ] `JWT_SECRET` Render ne generate kiya hai — kisi ke saath share na karein

## Troubleshooting
- **`Could not resolve placeholder 'DB_PASSWORD'`**: `DB_PASSWORD` environment variable set nahi hai.
- **`Communications link failure` / timeout**: Azure firewall me Render ka outbound IP allow nahi hai.
- **`Access denied`**: `DB_USERNAME` / `DB_PASSWORD` galat, ya password reset ke baad Render me update nahi kiya.
- **`Detected resolved migration not applied to database`** (V9.1 / V13.1): DB purana hai aur demo data nahi laga — `FLYWAY_EXTRA_LOCATION=classpath:db/none` karein.
- **`Migration checksum mismatch`**: kisi purani migration file ko edit kiya gaya. Original file wapas rakhein; DB ko manually na badlein.
- **Website par CORS error**: `FRONTEND_ORIGIN` bilkul website ke URL jaisa ho (https, bina trailing `/`).
- **Website khuli par data nahi aata**: `VITE_API_BASE_URL` build se pehle set nahi tha — set karke *Clear build cache & deploy*.
- **API 502 / health check fail**: Render → `dialoo-api` → Logs dekhein; free instance ka pehla start slow hota hai.

## Android / iOS app ko is API se jodna
`apps/web/.env.production` me `VITE_API_BASE_URL=https://<api>.onrender.com/api/v1` daalein aur `MOBILE-APP.md` ke release steps chalayein. Backend ke `FRONTEND_ORIGIN` me `https://localhost,capacitor://localhost` bhi comma se jodein.


## MSG91 OTP Widget se asli OTP login (DLT template ke bina)

Customer ka OTP login MSG91 widget se chalta hai: SMS MSG91 bhejta hai, code Dialoo ke apne 6 boxes me daalte hain, aur server MSG91 se token dobara verify karke login karata hai.

1. MSG91 dashboard → **OTP** me **do alag widgets** banayein (SMS channel enable): ek **Web** ke liye, ek **Mobile app** ke liye. Dono ka **Widget ID** aur **Token (tokenAuth)** alag copy karein.
2. Dashboard → **Authkey** copy karein (secret hai, sirf server par).
3. Authkey ki **IP Security** me Render API ke outbound IPs whitelist karein (ya testing ke liye IP security off karein). Warna server ka verify call fail ho sakta hai. Render → dialoo-api → Connect → Outbound me IPs milte hain.
4. Render → `dialoo-api` → Environment me set karein: `MSG91_WEB_WIDGET_ID`, `MSG91_WEB_TOKEN_AUTH`, `MSG91_MOBILE_WIDGET_ID`, `MSG91_MOBILE_TOKEN_AUTH`, `MSG91_AUTH_KEY` (ek hi, dono widgets ke liye), `OTP_DEV_MODE=false`. Jis platform ki widget-id + tokenAuth + `MSG91_AUTH_KEY` teeno set hon, wahi platform widget mode me chalega.
   - Website `GET /auth/otp/config` se **web** widget leti hai; Flutter app `GET /auth/otp/config?platform=mobile` se **mobile** widget leti hai. App me koi alag key/build setting nahi chahiye.
   - Purane `MSG91_WIDGET_ID` / `MSG91_TOKEN_AUTH` abhi bhi **web** widget ki tarah kaam karte hain (pehle `MSG91_WEB_*` dekha jata hai). `MSG91_MOBILE_*` khaali ho to app web wala widget hi use karti hai.
5. Redeploy karke apne number se login try karein.

**Dhyan dein:** ye sirf customer OTP login ko cover karta hai. Admin login 2FA aur Forgot password abhi bhi server-side SMS (`SMS_PROVIDER`) se chalte hain, jiske liye DLT template chahiye.

## Live tracking (Google Maps + WebSocket)

Poori detail: `docs/TRACKING.md` aur `docs/GOOGLE-MAPS-SETUP.md`.

1. Google Cloud me billing on karein, 4 APIs enable karein: Maps JavaScript, Places (New), Geocoding, Routes.
2. **Browser key** (HTTP referrer + Maps JavaScript/Places restriction) -> Render `dialoo-web` -> `VITE_GOOGLE_MAPS_API_KEY` aur `VITE_GOOGLE_MAP_ID` (build time, phir redeploy).
3. **Server key** (sirf Routes + Geocoding) -> Render `dialoo-api` -> `GOOGLE_MAPS_SERVER_API_KEY`. (Na daalein to bhi tracking chalegi, ETA seedhi doori se andaza hoga.)
4. `FRONTEND_ORIGIN` me website + app ke saare origins hon (ye WebSocket ka allow-list bhi hai).
5. Redeploy. Flyway `V16__tracking_v2_google_maps.sql` apne aap chalayega (sirf naye tables/columns).
6. Test: booking Accept -> Partner "I am on the way" (location allow) -> consumer page par live map, route, ETA.

Dhyan dein:
- WebSocket ke liye API instance sleep nahi hona chahiye (free plan par spin-down se connection tootega) - production me paid instance lein.
- Google ka billing alert + daily quota zaroor set karein. Server-side daily caps: `TRACKING_ROUTES_DAILY_LIMIT`, `GEOCODE_DAILY_LIMIT`.
- Background tracking (screen lock) ke liye `docs/BACKGROUND-LOCATION.md` follow karein; bina plugin ke app khula rakhna padta hai.
- Location sirf `ON_THE_WAY` se arrival tak share hoti hai; baad me live position delete, sampled history 7 din baad delete.
