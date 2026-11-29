import test from 'node:test';
import assert from 'node:assert/strict';
import { createPlacesSession } from '../src/shared/location/placesSession.js';
import { buildBookingPayload, blockingServiceability } from '../src/shared/location/bookingAddress.js';
import { emptyAddress } from '../src/shared/addressFields.js';

function fakeLib() {
  const log = { tokens: 0, requests: [], fields: [] };
  const lib = {
    AutocompleteSessionToken: class { constructor() { log.tokens += 1; this.n = log.tokens; } },
    AutocompleteSuggestion: { fetchAutocompleteSuggestions: async (req) => { log.requests.push(req); return { suggestions: Array.from({ length: 9 }, (_, i) => ({ placePrediction: { text: { toString: () => `Place ${i}` }, mainText: { toString: () => `Main ${i}` }, secondaryText: { toString: () => 'Budaun' }, toPlace: () => ({ id: `pid${i}`, location: { lat: () => 28.07, lng: () => 78.75 }, fetchFields: async (o) => { log.fields.push(o.fields); } }) } })).concat([{ queryPrediction: {} }]) }; } },
  };
  return { lib, log };
}

test('autocomplete: one session token for the whole search, new one after a place is chosen', async () => {
  const { lib, log } = fakeLib(); const s = createPlacesSession(lib);
  await s.suggest('kol', {}); await s.suggest('kolh', {}); await s.suggest('kolha', {});
  assert.equal(log.tokens, 1); assert.equal(log.requests[0].sessionToken, log.requests[2].sessionToken);
  const out = await s.suggest('kolhar', {}); await s.resolve(out[0]);
  assert.equal(s.hasSession(), false); await s.suggest('bare', {}); assert.equal(log.tokens, 2);
});
test('autocomplete: only the location field is requested, India bias, selected area bias, capped results, no query predictions', async () => {
  const { lib, log } = fakeLib(); const s = createPlacesSession(lib);
  const out = await s.suggest('kol', { bias: { lat: 28.1, lng: 78.7 }, lang: 'hi' });
  assert.equal(out.length, 6); assert.deepEqual(log.requests[0].includedRegionCodes, ['in']); assert.equal(log.requests[0].language, 'hi'); assert.equal(log.requests[0].locationBias.center.lat, 28.1);
  const p = await s.resolve(out[2]); assert.deepEqual(log.fields, [['location']]); assert.equal(p.lat, 28.07); assert.equal(p.placeId, 'pid2');
  assert.equal('locationRestriction' in log.requests[0], false);   // never limited to the current city
});

const addr = { ...emptyAddress(), houseNo: '12', locality: 'Kolhar', city: 'Sahaswan', state: 'Uttar Pradesh', pincode: '243638', landmark: 'temple', instructions: 'Call first', contactName: 'Sita', contactPhone: '+91 98765 43210' };
test('booking payload: destination is the confirmed booking address, snapshot parts and recipient contact included', () => {
  const p = buildBookingPayload({ providerId: 3, serviceId: 9, notes: ' leak ', when: 'NOW', couponCode: '', address: { fields: addr, coords: { lat: 28.0722, lng: 78.7506 }, label: 'Parents\' Home', savedId: 5, forSomeoneElse: true } });
  assert.equal(p.latitude, 28.0722); assert.equal(p.longitude, 78.7506); assert.equal(p.serviceAddress, '12, Near temple, Kolhar, Sahaswan, Uttar Pradesh - 243638');
  assert.equal(p.contactName, 'Sita'); assert.equal(p.contactPhone, '9876543210'); assert.equal(p.forSomeoneElse, true); assert.equal(p.sourceAddressId, 5);
  assert.equal(p.landmark, 'temple'); assert.equal(p.partnerInstructions, 'Call first'); assert.equal(p.pincode, '243638'); assert.equal(p.urgency, 'URGENT'); assert.equal(p.couponCode, null);
});
test('booking payload: no pin means no coordinates (never a default map centre) and a one-time address has no source id', () => {
  const p = buildBookingPayload({ providerId: 3, when: 'LATER', slot: '2026-12-01T10:00', address: { fields: addr, coords: null, label: 'One-time', savedId: null } });
  assert.equal(p.latitude, null); assert.equal(p.longitude, null); assert.equal(p.sourceAddressId, null); assert.equal(p.scheduledAt, '2026-12-01T10:00'); assert.equal(p.urgency, 'NORMAL');
});
test('booking payload cannot take the phone GPS position: the function has no such input', () => {
  const p = buildBookingPayload({ providerId: 1, when: 'NOW', gps: { lat: 1, lng: 2 }, currentLocation: { lat: 1, lng: 2 }, address: { fields: addr, coords: { lat: 28.07, lng: 78.75 } } });
  assert.equal(p.latitude, 28.07); assert.equal(p.longitude, 78.75);
});
test('only "outside coverage" (and being offline) blocks a booking; no partner online does not', () => {
  const t = (en) => en;
  assert.equal(blockingServiceability({ status: 'OUTSIDE_COVERAGE' }, t), 'Dialoo is not available at this location yet.');
  for (const s of ['SERVICEABLE', 'NO_PARTNERS_AVAILABLE', 'CATEGORY_UNAVAILABLE', 'TEMPORARILY_UNAVAILABLE']) assert.equal(blockingServiceability({ status: s }, t), null, s);
  assert.ok(blockingServiceability({ status: 'OFFLINE' }, t));
});
