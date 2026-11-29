import test from 'node:test';
import assert from 'node:assert/strict';
import { composeAddress, emptyAddress, fromSaved, labelFromSaved, mergePlace, savePayload, validateAddress } from '../src/shared/addressFields.js';

const t = (en) => en;

test('only area/village, city and a 6-digit PIN are mandatory (house number is optional: villages and shops often have none)', () => {
  assert.deepEqual(Object.keys(validateAddress(emptyAddress(), t)).sort(), ['city', 'locality', 'pincode']);
  const urban = { ...emptyAddress(), locality: 'Kolhar Road', city: 'Sahaswan', pincode: '243638' };
  assert.deepEqual(validateAddress(urban, t), {});
  const village = { ...emptyAddress(), building: 'Village Rampur, near canal', city: 'Budaun', pincode: '243601' };   // no house number, no locality
  assert.deepEqual(validateAddress(village, t), {});
});

test('PIN code must be 6 digits and not start with 0', () => {
  const base = { ...emptyAddress(), locality: 'Area', city: 'City' };
  for (const bad of ['', '12345', '1234567', '012345', 'abcdef']) assert.ok(validateAddress({ ...base, pincode: bad }, t).pincode, bad);
  assert.deepEqual(validateAddress({ ...base, pincode: '243638' }, t), {});
});

test('contact is optional when saving, mandatory (valid Indian mobile) when booking', () => {
  const ok = { ...emptyAddress(), locality: 'Area', city: 'City', pincode: '243638' };
  assert.deepEqual(validateAddress(ok, t), {});
  assert.deepEqual(Object.keys(validateAddress(ok, t, { requireContact: true })).sort(), ['contactName', 'contactPhone']);
  assert.ok(validateAddress({ ...ok, contactPhone: '12345' }, t).contactPhone);
  assert.deepEqual(validateAddress({ ...ok, contactName: 'Ravi', contactPhone: '+91 98765 43210' }, t, { requireContact: true }), {});
});

test('map/GPS results fill area, city and PIN but never overwrite what the customer typed', () => {
  const typed = { ...emptyAddress(), houseNo: '12-B', building: 'Shanti Apartments', landmark: 'Near temple', contactName: 'Ravi', contactPhone: '9876543210', instructions: 'Blue gate' };
  const m = mergePlace(typed, { locality: 'Kolhar', city: 'Sahaswan', pincode: '243638', state: 'Uttar Pradesh', district: 'Budaun' });
  assert.equal(m.houseNo, '12-B'); assert.equal(m.building, 'Shanti Apartments'); assert.equal(m.landmark, 'Near temple');
  assert.equal(m.contactName, 'Ravi'); assert.equal(m.instructions, 'Blue gate'); assert.equal(m.locality, 'Kolhar'); assert.equal(m.pincode, '243638');
});

test('missing map data is left empty, never fabricated', () => {
  const m = mergePlace(emptyAddress(), { locality: 'Kolhar' });
  assert.equal(m.city, ''); assert.equal(m.pincode, ''); assert.equal(m.district, '');
});

test('composed address keeps order, shows the landmark and never includes contact details', () => {
  const a = { ...emptyAddress(), houseNo: '12-B', building: 'Shanti Apartments', landmark: 'temple', locality: 'Kolhar', city: 'Sahaswan', state: 'Uttar Pradesh', pincode: '243638', contactPhone: '9876543210' };
  assert.equal(composeAddress(a), '12-B, Shanti Apartments, Near temple, Kolhar, Sahaswan, Uttar Pradesh - 243638');
});

test('a landmark the customer already phrased is not prefixed twice', () => {
  const base = { ...emptyAddress(), locality: 'Kolhar', city: 'Sahaswan' };
  assert.equal(composeAddress({ ...base, landmark: 'Near temple' }), 'Near temple, Kolhar, Sahaswan');
  assert.equal(composeAddress({ ...base, landmark: 'Opposite City School' }), 'Opposite City School, Kolhar, Sahaswan');
  assert.equal(composeAddress({ ...base, landmark: 'temple' }), 'Near temple, Kolhar, Sahaswan');
});

test('an old one-line saved address is accepted until the customer edits it', () => {
  const f = fromSaved({ address_line: 'Ward 4, near bus stand, Sahaswan', label: 'HOME' });
  assert.equal(f.__legacy, true); assert.deepEqual(validateAddress(f, t), {});
  assert.equal(composeAddress(f), 'Ward 4, near bus stand, Sahaswan');
  assert.ok(validateAddress({ ...f, __legacy: false }, t).city);   // once edited it must be structured
});

test('saved rows round-trip: city column, contact, instructions and labels', () => {
  const row = { address_line: '12, Kolhar, Sahaswan, Uttar Pradesh - 243638', house_no: '12', locality: 'Kolhar', city: 'Sahaswan', pincode: '243638', state: 'Uttar Pradesh', label: 'OTHER', custom_label: "Parents' Home", contact_name: 'Ravi', contact_phone: '9876543210', partner_instructions: 'Call first' };
  const f = fromSaved(row);
  assert.equal(f.city, 'Sahaswan'); assert.equal(f.contactName, 'Ravi'); assert.equal(f.instructions, 'Call first');
  assert.deepEqual(labelFromSaved(row), { label: 'OTHER', customLabel: "Parents' Home" });
  const body = savePayload(f, { label: 'OTHER', customLabel: "Parents' Home", isDefault: true }, { lat: 28.1, lng: 79.2 }, 'pid');
  assert.equal(body.customLabel, "Parents' Home"); assert.equal(body.isDefault, true); assert.equal(body.latitude, 28.1); assert.equal(body.partnerInstructions, 'Call first'); assert.equal(body.contactPhone, '9876543210');
  assert.equal(savePayload(f, { label: 'HOME', customLabel: 'ignored' }, null).customLabel, null);   // custom label only for "Other"
  assert.equal(savePayload(f, { label: 'HOME' }, null).latitude, null);                               // no pin = no coordinates (never a default map centre)
});

test('city of an address saved before the city column existed is recovered from its composed line', () => {
  const f = fromSaved({ address_line: '12, Kolhar Road, Sahaswan, Uttar Pradesh - 243638', house_no: '12', locality: 'Kolhar Road', pincode: '243638', state: 'Uttar Pradesh' });
  assert.equal(f.city, 'Sahaswan');
});
