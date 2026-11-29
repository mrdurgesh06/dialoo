import test from 'node:test';
import assert from 'node:assert/strict';
import { createLocationStore, LEGACY_KEYS, selectionFromAddress } from '../src/shared/location/locationStore.js';
import { distanceMeters, normalizeMobile, shortAddress } from '../src/shared/location/geoMath.js';

const memStore = () => { const m = new Map(); return { getItem: (k) => (m.has(k) ? m.get(k) : null), setItem: (k, v) => m.set(k, String(v)), removeItem: (k) => m.delete(k), keys: () => [...m.keys()], dump: () => Object.fromEntries(m) }; };
const SAHASWAN = { lat: 28.0722, lng: 78.7506 }; const BAREILLY = { lat: 28.367, lng: 79.4304 };
const addr = (o) => ({ id: 1, label: 'HOME', address_line: '12 Main Rd, Sahaswan', is_default: false, latitude: SAHASWAN.lat, longitude: SAHASWAN.lng, locality: 'Kolhar', city: 'Sahaswan', state: 'Uttar Pradesh', pincode: '243638', contact_phone: '9876543210', house_no: '12', ...o });

function rig(over = {}) {
  const calls = { pos: 0, reverse: 0, svc: 0, save: [], addAddress: 0 };
  const storage = over.storage || memStore(); const session = memStore();
  let clock = 1_000_000;
  const api = {
    serviceLocation: async () => over.server ?? {}, addresses: async () => { if (over.addressesFail?.()) throw new Error('boom'); return over.addresses ?? []; },
    saveServiceLocation: async (b) => { calls.save.push(b); return {}; },
    reverse: async (lat, lng) => { calls.reverse += 1; await (over.reverseDelay?.() ?? null); return { address: 'Kolhar, Sahaswan', locality: 'Kolhar', city: 'Sahaswan', state: 'Uttar Pradesh', pincode: '243638', cityId: 7, cityName: 'Sahaswan', serviceable: true }; },
    serviceability: async (lat, lng) => { calls.svc += 1; return over.svc ? over.svc(lat, lng) : { status: 'SERVICEABLE', cityId: 7, cityName: 'Sahaswan' }; },
    addAddress: async (b) => { calls.addAddress += 1; await new Promise((r) => setTimeout(r, 15)); return { id: 99 }; }, updateAddress: async (id) => ({ id }),
    deleteAddress: async () => ({}), setDefault: async () => ({}),
  };
  const position = { permission: async () => over.permission ?? 'granted', get: async () => { calls.pos += 1; await new Promise((r) => setTimeout(r, 10)); if (over.posError) throw over.posError; return { ...(over.gps || SAHASWAN), accuracy: over.accuracy ?? 20 }; } };
  const store = createLocationStore({ api, position, storage, session, now: () => clock });
  return { store, calls, storage, session, tick: (ms) => { clock += ms; } };
}
const user = { userId: 5, authed: true };

test('priority 1: a previously confirmed location wins over default address and GPS', async () => {
  const r = rig({ server: { latitude: 28.5, longitude: 79.0, precision: 'PIN', source: 'MAP' }, addresses: [addr({ is_default: true })], gps: BAREILLY });
  await r.store.start(user); const s = r.store.getState();
  assert.equal(s.selected.lat, 28.5); assert.equal(s.selected.confirmed, true); assert.equal(s.selected.source, 'MAP');
});
test('priority 2: default saved address is used (and is not written back as a "confirmed" choice)', async () => {
  const r = rig({ addresses: [addr({ id: 3, is_default: true, label: 'OFFICE' })], gps: BAREILLY });
  await r.store.start(user); const s = r.store.getState();
  assert.equal(s.selected.savedAddressId, 3); assert.equal(s.selected.label, 'Office'); assert.equal(s.selected.confirmed, false);
  assert.equal(r.calls.save.length, 0);
});
test('priority 3: first-time customer with permission granted gets GPS, unconfirmed, never saved server-side', async () => {
  const r = rig({ gps: BAREILLY }); await r.store.start(user); const s = r.store.getState();
  assert.equal(s.selected.source, 'GPS'); assert.equal(s.selected.confirmed, false); assert.equal(s.selected.lat, BAREILLY.lat); assert.equal(r.calls.save.length, 0);
});
test('permission not yet asked: no automatic GPS request, manual selection stays possible', async () => {
  const r = rig({ permission: 'prompt' }); await r.store.start(user);
  assert.equal(r.calls.pos, 0); assert.equal(r.store.getState().selected, null); assert.equal(r.store.getState().current.permission, 'prompt');
});
test('permission denied never blocks anything and never throws', async () => {
  const r = rig({ permission: 'denied' }); await r.store.start(user);
  assert.equal(r.store.getState().ready, true); assert.equal(r.store.getState().selected, null);
  const out = await rig({ posError: Object.assign(new Error('x'), { code: 'DENIED' }) }).store.locateAsSelection({});
  assert.equal(out.ok, false); assert.equal(out.error, 'DENIED');
});
test('GPS errors are classified: timeout, GPS off, unsupported', async () => {
  for (const [err, want] of [[{ code: 'FAILED', reason: 'TIMEOUT' }, 'TIMEOUT'], [{ code: 'FAILED', reason: 'UNAVAILABLE' }, 'GPS_OFF'], [{ code: 'UNSUPPORTED' }, 'UNSUPPORTED']]) {
    const r = rig({ posError: Object.assign(new Error('e'), err) }); await r.store.start({ userId: 1, authed: false });
    assert.equal((await r.store.detectCurrent({ force: true })).error, want);
  }
});
test('automatic GPS never replaces a confirmed selection, even if the phone is far away', async () => {
  const r = rig({ server: { latitude: 28.5, longitude: 79.0, source: 'MAP' }, gps: BAREILLY }); await r.store.start(user);
  assert.equal(r.store.getState().selected.lat, 28.5);
  await r.store.locateAsSelection({ auto: true }); assert.equal(r.store.getState().selected.lat, 28.5);
});
test('"you are somewhere else" suggestion: only when far, once per session, and a dismissal is remembered', async () => {
  const far = rig({ server: { latitude: SAHASWAN.lat, longitude: SAHASWAN.lng, source: 'MAP' }, gps: BAREILLY }); await far.store.start(user);
  assert.ok(far.store.getState().suggestion); assert.ok(far.store.getState().suggestion.distanceM > 2000);
  far.store.dismissSuggestion(); assert.equal(far.store.getState().suggestion, null);
  const again = createLocationStore({ api: { serviceLocation: async () => ({ latitude: SAHASWAN.lat, longitude: SAHASWAN.lng, source: 'MAP' }), addresses: async () => [], reverse: async () => ({}), serviceability: async () => ({ status: 'SERVICEABLE' }), saveServiceLocation: async () => ({}) },
    position: { permission: async () => 'granted', get: async () => ({ ...BAREILLY, accuracy: 10 }) }, storage: far.storage, session: memStore(), now: () => 1_000_000 + 3600_000 });
  await again.start(user); assert.equal(again.getState().suggestion, null);   // new session, same area, dismissed < 24 h ago
  const near = rig({ server: { latitude: SAHASWAN.lat, longitude: SAHASWAN.lng, source: 'MAP' }, gps: { lat: SAHASWAN.lat + 0.001, lng: SAHASWAN.lng } }); await near.store.start(user);
  assert.equal(near.store.getState().suggestion, null);
});
test('concurrent GPS requests are de-duplicated into one', async () => {
  const r = rig({ permission: 'prompt' }); await r.store.start(user);
  const all = await Promise.all([1, 2, 3, 4, 5].map(() => r.store.detectCurrent({ force: true })));
  assert.equal(r.calls.pos, 1); assert.ok(all.every((c) => c.status === 'ok'));
  await r.store.detectCurrent({}); assert.equal(r.calls.pos, 1);              // fresh fix reused, no second GPS call
});
test('reverse geocoding is de-duplicated for the same spot', async () => {
  const r = rig({ permission: 'prompt' }); await r.store.start(user);
  await Promise.all([r.store.reverse(SAHASWAN), r.store.reverse(SAHASWAN), r.store.reverse({ lat: SAHASWAN.lat + 0.00001, lng: SAHASWAN.lng })]);
  await r.store.reverse(SAHASWAN); assert.equal(r.calls.reverse, 1);
});
test('a stale serviceability answer for an earlier location never overwrites the current one', async () => {
  let release; const gate = new Promise((res) => { release = res; });
  const r = rig({ permission: 'prompt', svc: async (lat) => (lat > 28.3 ? gate.then(() => ({ status: 'OUTSIDE_COVERAGE' })) : { status: 'SERVICEABLE', cityId: 7, cityName: 'Sahaswan' }) });
  await r.store.start(user);
  r.store.select({ ...BAREILLY, needsCheck: true, source: 'MAP' });          // slow answer
  r.store.select({ ...SAHASWAN, needsCheck: true, source: 'MAP' });          // newer selection, fast answer
  await new Promise((x) => setTimeout(x, 5)); release(); await new Promise((x) => setTimeout(x, 5));
  assert.equal(r.store.getState().serviceability.status, 'SERVICEABLE'); assert.equal(r.store.getState().selected.lat, SAHASWAN.lat);
});
test('"no partners online" is not "outside coverage": the status is passed through untouched', async () => {
  const r = rig({ permission: 'prompt', svc: async () => ({ status: 'NO_PARTNERS_AVAILABLE', cityId: 7, cityName: 'Sahaswan' }) });
  await r.store.start(user); r.store.select({ ...SAHASWAN, needsCheck: true }); await new Promise((x) => setTimeout(x, 5));
  assert.equal(r.store.getState().serviceability.status, 'NO_PARTNERS_AVAILABLE');
});
test('browser storage holds only area-level data: no house number, contact or exact coordinates', async () => {
  const r = rig({ permission: 'prompt', addresses: [addr({ id: 4 })] }); await r.store.start(user);
  r.store.selectAddress(r.store.getState().addresses[0]);
  const raw = JSON.stringify(r.storage.dump());
  assert.ok(!raw.includes('9876543210'), 'phone'); assert.ok(!raw.includes('Main Rd'), 'street line'); assert.ok(!raw.includes(String(SAHASWAN.lat)), 'exact latitude');
  assert.ok(raw.includes('28.072'), 'rounded latitude is kept for fast restore');
  assert.deepEqual(r.calls.save.map((b) => [b.latitude, b.source, b.savedAddressId]), [[SAHASWAN.lat, 'SAVED', 4]]);   // exact pin goes to the account (server) only
});
test('account switch and logout remove the previous account\'s local traces; legacy unscoped keys are purged', async () => {
  const storage = memStore(); LEGACY_KEYS.forEach((k) => storage.setItem(k, '{"pos":{"lat":1,"lng":2}}'));
  const r = rig({ storage, permission: 'prompt', addresses: [addr()] }); await r.store.start({ userId: 1, authed: true });
  assert.deepEqual(LEGACY_KEYS.filter((k) => storage.getItem(k) !== null), []);
  r.store.select({ ...SAHASWAN, source: 'MAP', locality: 'Kolhar', city: 'Sahaswan', serviceable: true });
  assert.ok(storage.keys().some((k) => k.endsWith(':1')));
  await r.store.start({ userId: 2, authed: true });
  assert.ok(!storage.keys().some((k) => k.endsWith(':1')), 'account 1 traces gone'); assert.equal(r.store.getState().selected, null);
  r.store.select({ ...BAREILLY, source: 'MAP', serviceable: true }); r.store.clearAccount();
  assert.deepEqual(storage.keys(), []); assert.equal(r.store.getState().addresses.length, 0);
});
test('recents are limited to five, de-duplicated, and can be cleared', async () => {
  const r = rig({ permission: 'prompt' }); await r.store.start(user);
  for (let i = 0; i < 8; i += 1) r.store.select({ lat: 28 + i * 0.1, lng: 79, source: 'MAP', serviceable: true });
  r.store.select({ lat: 28.7, lng: 79, source: 'MAP', serviceable: true });
  assert.equal(r.store.getState().recents.length, 5); r.store.clearRecents(); assert.equal(r.store.getState().recents.length, 0);
});
test('a legacy address without a pin cannot be selected silently: the customer is asked to confirm it', async () => {
  const r = rig({ permission: 'prompt', addresses: [addr({ id: 8, latitude: null, longitude: null })] }); await r.store.start(user);
  assert.deepEqual(r.store.selectAddress(r.store.getState().addresses[0]), { needsConfirm: true }); assert.equal(r.store.getState().selected, null);
});
test('double-submitting "Save address" sends one request', async () => {
  const r = rig({ permission: 'prompt' }); await r.store.start(user);
  const [a, b] = await Promise.all([r.store.saveAddress({ addressLine: 'x' }), r.store.saveAddress({ addressLine: 'x' })]);
  assert.equal(r.calls.addAddress, 1); assert.equal(a.id, b.id);
});
test('deleting the selected saved address keeps the chosen place but drops the link', async () => {
  const rows = [addr({ id: 4 })];
  const r = rig({ permission: 'prompt', addresses: rows }); await r.store.start(user);
  r.store.selectAddress(rows[0]); rows.length = 0; await r.store.removeAddress(4);
  const s = r.store.getState(); assert.equal(s.selected.savedAddressId, null); assert.equal(s.selected.lat, SAHASWAN.lat);
});
test('geo helpers', () => {
  assert.ok(Math.abs(distanceMeters(SAHASWAN, BAREILLY) - 70000) < 8000);
  assert.equal(normalizeMobile('+91 98765-43210'), '9876543210'); assert.equal(normalizeMobile('1234'), null);
  assert.equal(shortAddress({ locality: 'Civil Lines', city: 'Bareilly' }), 'Civil Lines, Bareilly'); assert.equal(shortAddress({ city: 'Bareilly', locality: 'Bareilly' }), 'Bareilly');
  assert.equal(selectionFromAddress(addr({ label: 'OTHER', custom_label: "Parents' Home" })).label, "Parents' Home");
});

test('a failed saved-address request is reported (not shown as "no addresses") and recovers on retry', async () => {
  let fail = true;
  const r = rig({ permission: 'prompt', addresses: [addr({ id: 4 })], addressesFail: () => fail });
  await r.store.start(user);
  assert.equal(r.store.getState().addressesError, true); assert.equal(r.store.getState().addresses.length, 0);
  fail = false; assert.equal(await r.store.reloadAddresses(), true);
  assert.equal(r.store.getState().addressesError, false); assert.equal(r.store.getState().addresses.length, 1);
  fail = true; assert.equal(await r.store.reloadAddresses(), false); assert.equal(r.store.getState().addressesError, true);
});
