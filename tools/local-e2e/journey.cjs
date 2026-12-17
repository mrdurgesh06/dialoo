const fs = require('fs');
const { call, must, otpLogin, ok, results, phone } = require('./e2e.cjs');
const st = JSON.parse(fs.readFileSync('state.json', 'utf8'));
const LAT = 26.8467, LNG = 80.9462;
const money = (v) => Number(v);
const log = (...a) => console.log(...a);

async function book(customer, serviceId, extra = {}) {
  const pv = await must('POST', '/checkout/preview', { token: customer, body: { providerId: st.providerId, serviceId, latitude: LAT, longitude: LNG, ...extra } });
  const b = await must('POST', '/bookings', { token: customer, body: { providerId: st.providerId, serviceId, serviceAddress: 'House 12, Sector 1, Lucknow', description: 'E2E synthetic booking', latitude: LAT, longitude: LNG, city: 'Lucknow', quoteToken: pv.quoteToken, ...extra } });
  return { pv, b, id: b.id || b.bookingId };
}
const detail = (t, id) => must('GET', `/bookings/${id}`, { token: t });
const status = (t, id, s, more = {}) => call('PATCH', `/bookings/${id}/status`, { token: t, body: { status: s, ...more } });

(async () => {
  const partner = await otpLogin(st.pPhone, 'PROVIDER');
  const customer = await otpLogin(phone(2), 'CUSTOMER');
  const intruder = await otpLogin(phone(3), 'CUSTOMER');
  const out = {};

  // ---------- FIXED_PRICE with additional work ----------
  {
    const { pv, id } = await book(customer, 11);
    ok('FIXED preview total = ₹149 (FREE mode, no fee)', money(pv.total) === 149 && pv.revenueMode === 'FREE', JSON.stringify(pv));
    const d0 = await detail(customer, id);
    log('detail keys', Object.keys(d0).join(','));
    ok('intruder cannot read booking', (await call('GET', `/bookings/${id}`, { token: intruder })).status >= 400);
    ok('intruder cannot accept', (await status(intruder, id, 'ACCEPTED')).status >= 400);
    ok('customer cannot accept own booking', (await status(customer, id, 'ACCEPTED')).status >= 400);
    ok('accept', (await status(partner, id, 'ACCEPTED')).status === 200);
    ok('duplicate accept rejected', (await status(partner, id, 'ACCEPTED')).status >= 400);
    ok('on the way', (await status(partner, id, 'ON_THE_WAY')).status === 200);
    ok('wrong start code rejected', (await status(partner, id, 'IN_PROGRESS', { startCode: '0000' === d0.start_code ? '1111' : '0000' })).status >= 400);
    const code = d0.start_code || d0.startCode;
    ok('customer sees 4-digit start code', /^[0-9]{4}$/.test(code || ''), JSON.stringify(d0).slice(0, 300));
    const pDetail = await detail(partner, id);
    ok('partner does not see start code', !pDetail.start_code && !pDetail.startCode);
    ok('start with code', (await status(partner, id, 'IN_PROGRESS', { startCode: code })).status === 200);
    const key = require('crypto').randomUUID();
    const aw = await call('POST', `/bookings/${id}/additional-work`, { token: partner, body: { requestKey: key, description: 'Replace capacitor', reason: 'Capacitor failed', items: [{ kind: 'MATERIAL', description: 'Fan capacitor', quantity: 1, unitPrice: 60 }, { kind: 'LABOUR', description: 'Fitting', quantity: 1, unitPrice: 40 }] } });
    ok('additional work requested', aw.status === 200 || aw.status === 201, JSON.stringify(aw.data));
    const awDup = await call('POST', `/bookings/${id}/additional-work`, { token: partner, body: { requestKey: key, description: 'Replace capacitor', reason: 'Capacitor failed', items: [{ kind: 'MATERIAL', description: 'Fan capacitor', quantity: 1, unitPrice: 60 }, { kind: 'LABOUR', description: 'Fitting', quantity: 1, unitPrice: 40 }] } });
    const awId = aw.data?.id || aw.data?.workId;
    ok('same request key is idempotent', [200, 201, 409].includes(awDup.status) && (awDup.status === 409 || (awDup.data?.id || awDup.data?.workId) === awId), JSON.stringify(awDup.data));
    ok('partner cannot approve own additional work', (await call('PUT', `/bookings/${id}/additional-work/${awId}/decision`, { token: partner, body: { approved: true } })).status >= 400);
    ok('customer approves additional work', (await call('PUT', `/bookings/${id}/additional-work/${awId}/decision`, { token: customer, body: { approved: true } })).status === 200);
    const d1 = await detail(customer, id);
    ok('total = 149 + 100 after approval', money(d1.total_amount) === 249, `total=${d1.total_amount}`);
    ok('wrong final amount rejected', (await status(partner, id, 'COMPLETED', { finalAmount: 149 })).status >= 400);
    ok('complete with agreed total', (await status(partner, id, 'COMPLETED', { finalAmount: 249 })).status === 200);
    const pay = await call('POST', `/bookings/${id}/payment-received`, { token: partner, body: { method: 'UPI' } });
    ok('payment recorded', pay.status === 200, JSON.stringify(pay.data));
    ok('duplicate payment rejected or idempotent', [200, 400, 409].includes((await call('POST', `/bookings/${id}/payment-received`, { token: partner, body: { method: 'UPI' } })).status));
    const d2 = await detail(customer, id);
    ok('receipt data: PAID + 249', String(d2.payment_status).toUpperCase() === 'PAID' && money(d2.total_amount) === 249, `${d2.payment_status} ${d2.total_amount}`);
    ok('receipt carries Hindi service name', /[ऀ-ॿ]/.test(d2.service_name_hi || ''), d2.service_name_hi);
    const rv = await call('POST', '/reviews', { token: customer, body: { bookingId: id, rating: 5, comment: 'Great local test' } });
    ok('review posted', rv.status === 200 || rv.status === 201, JSON.stringify(rv.data));
    ok('duplicate review rejected', (await call('POST', '/reviews', { token: customer, body: { bookingId: id, rating: 4, comment: 'again' } })).status >= 400);
    ok('intruder cannot review', (await call('POST', '/reviews', { token: intruder, body: { bookingId: id, rating: 1, comment: 'x' } })).status >= 400);
    const cp = await call('POST', `/bookings/${id}/complaints`, { token: customer, body: { category: 'EXTRA_CHARGES', subject: 'Check capacitor charge', description: 'Synthetic complaint for local testing' } });
    ok('complaint raised', cp.status === 200 || cp.status === 201, JSON.stringify(cp.data));
    ok('intruder cannot complain', (await call('POST', `/bookings/${id}/complaints`, { token: intruder, body: { category: 'OTHER', subject: 'x', description: 'y' } })).status >= 400);
    const rebook = await call('POST', '/checkout/preview', { token: customer, body: { providerId: st.providerId, serviceId: 11, latitude: LAT, longitude: LNG } });
    ok('rebook preview at current rate', rebook.status === 200 && money(rebook.data.total) === 149);
    out.fixed = { id, awId, complaint: cp.data?.id };
  }

  // ---------- HOURLY ----------
  {
    const { pv, id } = await book(customer, 13, { requestedMinutes: 100 });
    log('hourly basis', JSON.stringify(pv.pricingBasis), pv.total);
    ok('HOURLY 100 min → rounded to 120 min = ₹400', money(pv.total) === 400, JSON.stringify(pv.pricingBasis) + ' ' + pv.total);
    const code = (await detail(customer, id)).start_code;
    for (const s of ['ACCEPTED', 'ON_THE_WAY']) await status(partner, id, s);
    ok('hourly start', (await status(partner, id, 'IN_PROGRESS', { startCode: code })).status === 200);
    const aw = await call('POST', `/bookings/${id}/additional-work`, { token: partner, body: { requestKey: require('crypto').randomUUID(), description: 'Extra 30 minutes', reason: 'More rooms', extraMinutes: 30 } });
    ok('extra time requested', [200, 201].includes(aw.status), JSON.stringify(aw.data));
    ok('customer rejects extra time', (await call('PUT', `/bookings/${id}/additional-work/${aw.data?.id}/decision`, { token: customer, body: { approved: false } })).status === 200);
    const d = await detail(customer, id);
    ok('rejected extra time leaves total ₹400', money(d.total_amount) === 400, d.total_amount);
    ok('hourly complete', (await status(partner, id, 'COMPLETED', { finalAmount: 400 })).status === 200);
    out.hourly = { id };
  }

  // ---------- UNIT_BASED ----------
  {
    const { pv, id } = await book(customer, 14, { requestedQuantity: 3 });
    ok('UNIT 3 batteries × ₹100 = ₹300', money(pv.total) === 300, JSON.stringify(pv.pricingBasis) + ' ' + pv.total);
    const below = await call('POST', '/checkout/preview', { token: customer, body: { providerId: st.providerId, serviceId: 14, requestedQuantity: 0, latitude: LAT, longitude: LNG } });
    ok('quantity below minimum rejected', below.status >= 400, JSON.stringify(below.data));
    const code = (await detail(customer, id)).start_code;
    for (const s of ['ACCEPTED', 'ON_THE_WAY']) await status(partner, id, s);
    await status(partner, id, 'IN_PROGRESS', { startCode: code });
    const aw = await call('POST', `/bookings/${id}/additional-work`, { token: partner, body: { requestKey: require('crypto').randomUUID(), description: 'One more battery', reason: 'Fourth battery found', extraQuantity: 1 } });
    ok('extra unit requested', [200, 201].includes(aw.status), JSON.stringify(aw.data));
    await call('PUT', `/bookings/${id}/additional-work/${aw.data?.id}/decision`, { token: customer, body: { approved: true } });
    const d = await detail(customer, id);
    ok('approved extra unit → ₹400', money(d.total_amount) === 400, d.total_amount);
    ok('unit complete', (await status(partner, id, 'COMPLETED', { finalAmount: 400 })).status === 200);
    out.unit = { id };
  }

  // ---------- INSPECTION_QUOTE ----------
  {
    const { pv, id } = await book(customer, 36);
    log('inspection preview', JSON.stringify(pv.inspectionPolicy), pv.total);
    ok('INSPECTION visit = ₹199', money(pv.total) === 199, pv.total);
    const code = (await detail(customer, id)).start_code;
    for (const s of ['ACCEPTED', 'ON_THE_WAY']) await status(partner, id, s);
    const quoteEarly = await call('POST', `/bookings/${id}/inspection-quotations`, { token: partner, body: { description: 'x', validityHours: 24, items: [{ item: { kind: 'LABOUR', description: 'x', quantity: 1, unitPrice: 1 }, unit: 'job' }] } });
    ok('quotation refused before arrival', quoteEarly.status >= 400);
    const arr = await call('POST', `/bookings/${id}/tracking/arrive?manual=true`, { token: partner });
    ok('manual arrival recorded', arr.status === 200, JSON.stringify(arr.data));
    ok('customer cannot mark arrival', (await call('POST', `/bookings/${id}/tracking/arrive?manual=true`, { token: customer })).status >= 400);
    ok('cannot start before quotation approved', (await status(partner, id, 'IN_PROGRESS', { startCode: code })).status >= 400);
    const q = await call('POST', `/bookings/${id}/inspection-quotations`, { token: partner, body: { description: 'Earthing rework', durationMinutes: 120, validityHours: 24, discount: 0, items: [{ item: { kind: 'LABOUR', description: 'Earthing pit', quantity: 1, unitPrice: 800 }, unit: 'job' }, { item: { kind: 'MATERIAL', description: 'Copper plate', quantity: 1, unitPrice: 500 }, unit: 'piece' }] } });
    ok('quotation drafted', [200, 201].includes(q.status), JSON.stringify(q.data));
    const qid = q.data?.id || q.data?.quotationId;
    ok('customer cannot approve a draft', (await call('PUT', `/bookings/${id}/inspection-quotations/${qid}/action`, { token: customer, body: { action: 'APPROVE' } })).status >= 400);
    ok('quotation submitted', (await call('PUT', `/bookings/${id}/inspection-quotations/${qid}/action`, { token: partner, body: { action: 'SUBMIT' } })).status === 200);
    ok('customer approves quotation', (await call('PUT', `/bookings/${id}/inspection-quotations/${qid}/action`, { token: customer, body: { action: 'APPROVE' } })).status === 200);
    const d = await detail(customer, id);
    log('inspection total after approve', d.total_amount);
    ok('quote credited on approval: 1300 (fee credited)', money(d.total_amount) === 1300, d.total_amount);
    ok('start after approval', (await status(partner, id, 'IN_PROGRESS', { startCode: code })).status === 200);
    ok('inspection complete', (await status(partner, id, 'COMPLETED', { finalAmount: money(d.total_amount) })).status === 200);
    out.inspection = { id, qid };
  }

  // ---------- Negative lifecycle ----------
  {
    const r = await book(customer, 11);
    ok('partner rejects request', (await status(partner, r.id, 'REJECTED', { reason: 'Busy' })).status === 200);
    ok('rejected booking cannot be accepted', (await status(partner, r.id, 'ACCEPTED')).status >= 400);
    const c = await book(customer, 11);
    ok('partner must reject, not cancel, a request', (await status(partner, c.id, 'CANCELLED', { reason: 'x' })).status >= 400);
    ok('customer cancels', (await status(customer, c.id, 'CANCELLED', { reason: 'Changed plans' })).status === 200);
    ok('cancelled booking cannot be completed', (await status(partner, c.id, 'COMPLETED', { finalAmount: 149 })).status >= 400);
    ok('manual expiry refused', (await status(partner, (await book(customer, 11)).id, 'EXPIRED')).status >= 400);
    ok('tampered quote token rejected', (await call('POST', '/bookings', { token: customer, body: { providerId: st.providerId, serviceId: 13, serviceAddress: 'x street', latitude: LAT, longitude: LNG, quoteToken: 'tampered.token.value', requestedMinutes: 60 } })).status >= 400);
    ok('unauthenticated booking list refused', (await call('GET', '/bookings')).status === 401 || (await call('GET', '/bookings')).status === 403);
    out.negative = { rejected: r.id, cancelled: c.id };
  }

  fs.writeFileSync('journey_out.json', JSON.stringify(out));
  const fails = results.filter((r) => r[0] === 'FAIL');
  console.log(`\n${results.length - fails.length}/${results.length} passed`);
  fs.writeFileSync('journey_results.json', JSON.stringify(results, null, 1));
})().catch((e) => { console.error('ABORT', e.message); const fails = results.filter((r) => r[0] === 'FAIL'); console.log(`${results.length - fails.length}/${results.length} before abort`); process.exit(1); });
