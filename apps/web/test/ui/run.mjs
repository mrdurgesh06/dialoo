import { pathToFileURL } from 'node:url';
import { JSDOM } from 'jsdom';  // dev-only: npm i -D jsdom
import { build } from 'esbuild';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import fs from 'node:fs';
import os from 'node:os';
const here = path.dirname(fileURLToPath(import.meta.url));
const dom = new JSDOM('<!doctype html><html lang="en"><body></body></html>', { url: 'http://localhost/', pretendToBeVisual: true });
const w = dom.window;
for (const k of ['window', 'document', 'localStorage', 'sessionStorage', 'history', 'location', 'Event', 'MouseEvent', 'HTMLElement', 'Node', 'CustomEvent', 'KeyboardEvent']) { try { Object.defineProperty(globalThis, k, { value: w[k], configurable: true, writable: true }); } catch {} }
Object.defineProperty(globalThis, 'navigator', { value: w.navigator, configurable: true });
globalThis.IS_REACT_ACT_ENVIRONMENT = true; w.IS_REACT_ACT_ENVIRONMENT = true;
globalThis.requestAnimationFrame = (f) => setTimeout(f, 0); globalThis.cancelAnimationFrame = clearTimeout;
globalThis.matchMedia = w.matchMedia = () => ({ matches: false, addEventListener() {}, removeEventListener() {} });
w.scrollTo = () => {}; w.HTMLElement.prototype.scrollIntoView = () => {}; w.HTMLElement.prototype.scrollBy = () => {};

// ---------- fake backend ----------
const db = { addresses: [{ id: 1, label: 'HOME', custom_label: null, address_line: '12, Kolhar, Sahaswan, Uttar Pradesh - 243638', is_default: true, latitude: 28.0722, longitude: 78.7506, place_id: null, house_no: '12', building: '', landmark: 'Near temple', locality: 'Kolhar', city: 'Sahaswan', district: 'Budaun', state: 'Uttar Pradesh', pincode: '243638', country: 'India', contact_name: 'Ravi Kumar', contact_phone: '9876543210', partner_instructions: null, needs_confirmation: false }] };
let calls = []; let photoMode = null; let photoCounter = 0; let svcOverride = null; let gps = { lat: 28.0722, lng: 78.7506 }; let gpsCalls = 0;
const json = (data, status = 200) => Promise.resolve({ ok: status < 400, status, json: async () => data });
globalThis.fetch = w.fetch = async (url, init = {}) => {
  const u = String(url).replace('http://localhost:8080/api/v1', ''); const m = init.method || 'GET'; const b = init.body instanceof FormData ? { multipart: true } : init.body ? JSON.parse(init.body) : undefined;
  calls.push({ m, u, b, i: calls.length });
  if (m === 'GET' && u.startsWith('/cities')) return json([{ id: 7, name: 'Sahaswan', district: 'Budaun', state: 'Uttar Pradesh', latitude: 28.07, longitude: 78.75 }]);
  if (u === '/me/booking-photo-drafts/config') return json({ enabled: photoMode !== null, maxPhotos: 5, maxVideos: 2, videoMb: 25, videoSeconds: 30, webp: true });
  if (m === 'POST' && u === '/me/booking-photo-drafts') {
    photoCounter += 1;
    return photoMode === 'second-fails' && photoCounter === 2
      ? json({ error: 'Simulated upload failure' }, 502) : json({ id: `photo-${photoCounter}` });
  }
  if (m === 'GET' && u.startsWith('/me/addresses')) return json(db.addresses.map((a) => ({ ...a })));
  if (m === 'GET' && u.startsWith('/me/service-location')) return json({});
  if (m === 'GET' && u.startsWith('/serviceability')) return json(svcOverride || { status: 'SERVICEABLE', cityId: 7, cityName: 'Sahaswan' });
  if (m === 'GET' && u.startsWith('/geo/reverse')) return json({ address: 'Kolhar, Sahaswan, Uttar Pradesh 243638', locality: 'Kolhar', city: 'Sahaswan', district: 'Budaun', state: 'Uttar Pradesh', pincode: '243638', cityId: 7, cityName: 'Sahaswan', serviceable: true });
  if (m === 'GET' && u.includes('coupons')) return json([{ code: 'SAVE50', title: 'Save 50', description: 'Flat 50 off', discount_type: 'FLAT', discount_value: 50 }]);
  if (m === 'GET' && /^\/providers\/\d+/.test(u)) return json({ services: [{ id: 13, name: 'Tap replacement', price: 129 }] });
  if (m === 'POST' && u.endsWith('/me/addresses')) { db.addresses.push({ ...b, id: 55, address_line: b.addressLine, is_default: false, contact_name: b.contactName, contact_phone: b.contactPhone, partner_instructions: b.partnerInstructions, house_no: b.houseNo }); return json({ id: 55 }); }
  if (m === 'DELETE' && /\/me\/addresses\/\d+$/.test(u)) { const id = Number(u.split('/').pop()); db.addresses = db.addresses.filter((a) => a.id !== id); return json({ deleted: true }); }
  if (m === 'POST' && u.endsWith('/bookings')) return json({ id: 900 });
  if (m === 'POST' && u.endsWith('/checkout/preview')) {
    const price = b.serviceId === 13 ? 129 : 499;
    return json({ serviceAmount: price, visitFee: 0, taxAmount: 0, discount: 0, total: price,
      quoteToken: `proof-${b.providerId}-${b.serviceId}`, quoteValidSeconds: 300 });
  }
  if (m === 'POST' && u === '/auth/register/start') return json({ registrationId: 'reg-'.padEnd(32, 'x'), mobile: b.mobile, otpMode: 'local', expiresInSeconds: 300, resendInSeconds: 30, devOtp: '123456' });
  if (m === 'POST' && u === '/auth/otp/request') return b.mobile === '9000000000'
    ? json({ error: 'This mobile number is not registered. Please create an account.', code: 'NOT_REGISTERED' }, 404)
    : json({ message: 'OTP sent', otpMode: 'local', expiresInSeconds: 300, resendInSeconds: 30 });
  if (m === 'PUT') return json({});
  return json([]);
};
Object.defineProperty(w.navigator, 'geolocation', { configurable: true, value: { getCurrentPosition: (ok) => { gpsCalls += 1; setTimeout(() => ok({ coords: { latitude: gps.lat, longitude: gps.lng, accuracy: 25 } }), 5); } } });

const out = await build({ entryPoints: [path.join(here, 'entry.jsx')], bundle: true, write: false, format: 'esm', platform: 'node', jsx: 'automatic', loader: { '.css': 'empty', '.js': 'jsx' },
  define: { 'import.meta.env': JSON.stringify({ VITE_API_BASE_URL: 'http://localhost:8080/api/v1', VITE_GOOGLE_MAPS_API_KEY: '', VITE_GOOGLE_MAP_ID: '' }) }, nodePaths: [path.join(here, '../../node_modules')], logLevel: 'error', external: [] });
const file = path.join(os.tmpdir(), `dialoo-ui-smoke-${process.pid}.mjs`); fs.writeFileSync(file, out.outputFiles[0].text);
const { run, results: partial } = await import(pathToFileURL(file).href); fs.rmSync(file, { force: true });
const H = { calls: new Proxy([], { get: (_, p) => (p === 'length' ? calls.length : typeof p === 'string' && p in Array.prototype ? calls[p].bind(calls) : calls[p]) }), db, setPhotoMode: (mode) => { photoMode = mode; photoCounter = 0; }, gpsCalls: () => gpsCalls, setGps: (g) => { gps = g; }, setServiceability: (s) => { svcOverride = s; },
  reset: () => { calls.length = 0; gpsCalls = 0; photoMode = null; photoCounter = 0; w.localStorage.clear(); w.sessionStorage.clear(); db.addresses = [{ ...db.__seed }]; svcOverride = null; gps = { lat: 28.0722, lng: 78.7506 }; } };
db.__seed = { ...db.addresses[0] };
Object.defineProperty(H, 'calls', { get: () => calls });
let res; let crash = null; try { res = await run(H); } catch (e) { crash = e; res = partial; console.log('CRASH:', e.message, '\nDOM text:', document.body.textContent.replace(/\s+/g, ' ').slice(0, 700)); }
let bad = 0; for (const [s, n, x] of res) { if (s === 'FAIL') bad += 1; console.log(s, n, x ? `\n     ${x}` : ''); }
console.log(`\n${res.length - bad} passed, ${bad} failed${crash ? ' (run aborted)' : ''}`); process.exit(bad || crash ? 1 : 0);
