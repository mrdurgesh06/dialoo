import test from 'node:test';
import assert from 'node:assert/strict';
import { applicationBody, defaultOffer, emptyDraft, firstOpenStep, offerProblems, stepProblem } from '../src/features/partner/onboardingRules.js';

const fan = { id: 1, name: 'Fan repair', name_hi: 'पंखा मरम्मत', category_id: 10, pricing_type: 'FIXED_PRICE', allowed_pricing_models: ['FIXED', 'STARTING_FROM'],
  base_price: 199, recommended_partner_price: 249, min_partner_price: 100, max_partner_price: 600, duration_minutes: 45, requires_qualification: false };
const gas = { id: 2, name: 'Gas line', category_id: 11, pricing_type: 'INSPECTION_QUOTE', allowed_pricing_models: ['INSPECTION', 'CUSTOM_QUOTE'],
  base_price: 150, min_partner_price: null, max_partner_price: null, duration_minutes: 60, requires_qualification: true };
const catalog = [fan, gas];

const ready = () => ({ ...emptyDraft(), businessName: 'Ramesh Works', categoryIds: [10, 11], primaryCategoryId: 10, serviceIds: [1, 2],
  offers: { 1: defaultOffer(fan), 2: defaultOffer(gas) }, city: 'Budaun', address: 'Main road, Budaun', qualificationDeclared: true, termsAccepted: true });

test('a new offer starts from the reference price and the basis default model', () => {
  const o = defaultOffer(fan);
  assert.equal(o.price, '249');
  assert.equal(o.pricingModel, 'FIXED');
  assert.equal(defaultOffer(gas).pricingModel, 'INSPECTION');
  assert.deepEqual(offerProblems(fan, o), []);
});

test('offer problems: model fit, range, visit charge and bounds', () => {
  const o = defaultOffer(fan);
  assert.equal(offerProblems(fan, { ...o, pricingModel: 'PER_HOUR' })[0][0], 'pricingModel');
  assert.equal(offerProblems(fan, { ...o, price: '50' })[0][0], 'price');
  assert.equal(offerProblems(fan, { ...o, price: '50', enabled: false }).length, 0, 'an offer switched off may sit outside the range');
  assert.equal(offerProblems(fan, { ...o, price: '0' })[0][0], 'price');
  assert.equal(offerProblems(fan, { ...o, price: '199.999' })[0][0], 'price');
  assert.equal(offerProblems(fan, { ...o, visitCharge: '5001' })[0][0], 'visitCharge');
  assert.equal(offerProblems(gas, { ...defaultOffer(gas), visitCharge: '50' })[0][0], 'visitCharge');
  assert.equal(offerProblems(gas, { ...defaultOffer(gas), pricingModel: 'CUSTOM_QUOTE', price: '0' }).length, 0);
  assert.equal(offerProblems(fan, { ...o, durationMinutes: '4' })[0][0], 'durationMinutes');
  assert.equal(offerProblems(fan, { ...o, experienceYears: '71' })[0][0], 'experienceYears');
});

test('each step blocks until it is complete', () => {
  const d = ready();
  for (let s = 3; s <= 8; s += 1) assert.equal(stepProblem(s, d, catalog), null, `step ${s}`);
  assert.ok(stepProblem(3, { ...d, businessName: 'ab' }, catalog));
  assert.ok(stepProblem(4, { ...d, categoryIds: [] }, catalog));
  assert.ok(stepProblem(4, { ...d, primaryCategoryId: 99 }, catalog));
  assert.ok(stepProblem(5, { ...d, serviceIds: [] }, catalog));
  assert.match(stepProblem(6, { ...d, offers: { ...d.offers, 1: { ...d.offers[1], price: '5' } } }, catalog)[0], /^Fan repair: /);
  assert.ok(stepProblem(7, { ...d, address: '' }, catalog));
  assert.ok(stepProblem(7, { ...d, serviceRadiusKm: '0' }, catalog));
  assert.ok(stepProblem(7, { ...d, schedule: d.schedule.map((x) => ({ ...x, opens: null, closes: null })) }, catalog));
  assert.ok(stepProblem(7, { ...d, schedule: [{ weekday: 1, opens: '18:00', closes: '09:00' }] }, catalog));
  assert.ok(stepProblem(8, { ...d, qualificationDeclared: false }, catalog), 'a service needing verification needs the declaration');
  assert.equal(stepProblem(8, { ...d, serviceIds: [1], qualificationDeclared: false }, catalog), null);
  assert.ok(stepProblem(8, { ...d, termsAccepted: false }, catalog));
});

test('a resumed draft never skips an incomplete step', () => {
  assert.equal(firstOpenStep(ready(), catalog), 9);
  assert.equal(firstOpenStep({ ...ready(), address: '' }, catalog), 7);
  assert.equal(firstOpenStep(emptyDraft(), []), 3);
});

test('the application body carries the primary category, every category and server-checked offers', () => {
  const body = applicationBody(ready(), catalog);
  assert.equal(body.categoryId, 10);
  assert.deepEqual(body.categoryIds, [10, 11]);
  assert.deepEqual(body.serviceIds, [1, 2]);
  assert.equal(body.offers.length, 2);
  assert.equal(body.offers[1].visitCharge, 0, 'inspection offers never carry a separate visit charge');
  assert.equal(body.priceFrom, 150);
  assert.equal(body.serviceRadiusKm, 10);
  assert.equal(body.offers[0].durationMinutes, 45);
});
