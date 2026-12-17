const { call, must, otpLogin, adminLogin, phone } = require('./e2e.cjs');
(async () => {
  const admin = await adminLogin();
  const policies = {
    11: { minimum: 100, recommended: 149, maximum: 300, pricingType: 'FIXED_PRICE' },
    13: { minimum: 150, recommended: 200, maximum: 400, pricingType: 'HOURLY', minimumMinutes: 60, estimatedMinutes: 90, incrementMinutes: 30 },
    14: { minimum: 80, recommended: 100, maximum: 200, pricingType: 'UNIT_BASED', unit: 'battery', minimumUnits: 1 },
    36: { minimum: 0, recommended: 199, maximum: 400, pricingType: 'INSPECTION_QUOTE', inspectionFeePolicy: 'CREDIT_ON_APPROVAL', includedEn: 'Earthing test', includedHi: 'अर्थिंग जाँच', excludedEn: 'Parts', excludedHi: 'पुर्ज़े' },
  };
  for (const [id, p] of Object.entries(policies)) console.log('policy', id, (await call('PUT', `/admin/services/${id}/pricing`, { token: admin, body: p })).status);
  const pPhone = phone(1);
  const partner = await otpLogin(pPhone, 'PROVIDER');
  const ap = await call('POST', '/providers/apply', { token: partner, body: { businessName: 'E2E Electric Works', categoryId: 1, description: 'Synthetic local test partner', address: 'Sector 1, Lucknow', city: 'Lucknow', priceFrom: 100, yearsExperience: 5, serviceIds: [11, 13, 14, 36], emergencyAvailable: false, latitude: 26.8467, longitude: 80.9462 } });
  console.log('apply', ap.status, JSON.stringify(ap.data).slice(0, 200));
  const prov = await must('GET', '/provider/me', { token: partner });
  console.log('provider', prov.id, prov.status);
  const dec = await call('PATCH', `/admin/providers/${prov.id}/status`, { token: admin, body: { status: 'APPROVED', note: 'local e2e', verificationLevel: 'VERIFIED' } });
  console.log('approve', dec.status, JSON.stringify(dec.data).slice(0, 200));
  const sp = await must('GET', '/provider/service-pricing', { token: partner });
  console.log('pricing rows', JSON.stringify(sp).slice(0, 600));
  require('fs').writeFileSync('state.json', JSON.stringify({ pPhone, providerId: prov.id }));
})().catch((e) => { console.error(e.message); process.exit(1); });
