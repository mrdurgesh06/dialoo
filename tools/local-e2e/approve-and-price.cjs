const fs=require('fs');const { call, must, otpLogin, adminLogin } = require('./e2e.cjs');
(async () => {
  const st = JSON.parse(fs.readFileSync('state.json','utf8'));
  const admin = await adminLogin();
  const dec = await call('PATCH', `/admin/providers/${st.providerId}/status`, { token: admin, body: { status: 'APPROVED', note: 'local e2e' } });
  console.log('approve', dec.status, JSON.stringify(dec.data).slice(0, 160));
  const partner = await otpLogin(st.pPhone, 'PROVIDER');
  for (const [id, price] of [[11, 149], [13, 200], [14, 100], [36, 199]]) {
    const r = await call('PUT', `/provider/service-pricing/${id}`, { token: partner, body: { price, enabled: true } });
    console.log('offer', id, r.status, JSON.stringify(r.data).slice(0, 160));
  }
  console.log('avail', (await call('PATCH', '/provider/availability', { token: partner, body: { availableNow: true } })).status);
})().catch((e) => { console.error(e.message); process.exit(1); });
