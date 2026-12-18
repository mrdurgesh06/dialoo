// Admin Hindi catalogue behaviour through the Admin API used by the editors (local only).
const { call, must, adminLogin, ok, results } = require('./e2e.cjs');
const svcRow = async (admin, id) => (await must('GET', '/admin/services', { token: admin })).find((s) => s.id === id);
(async () => {
  const admin = await adminLogin();
  const base = { categoryId: 1, basePrice: 249, durationMinutes: 45 };
  const created = await must('POST', '/admin/services', { token: admin, body: { ...base, name: `E2E Switch fitting ${Date.now() % 100000}`, nameHi: '  स्विच फिटिंग  ' } });
  const id = created.id; const created_name = (await svcRow(admin, created.id)).name;
  let r = await svcRow(admin, id);
  ok('create stores trimmed Hindi', r.name_hi === 'स्विच फिटिंग', r.name_hi);
  await must('PUT', `/admin/services/${id}`, { token: admin, body: { ...base, name: created_name } });
  r = await svcRow(admin, id);
  ok('update with Hindi omitted + same English keeps Hindi', r.name_hi === 'स्विच फिटिंग', r.name_hi);
  await must('PUT', `/admin/services/${id}`, { token: admin, body: { ...base, name: created_name, nameHi: 'स्विच लगाना' } });
  ok('update replaces Hindi', (await svcRow(admin, id)).name_hi === 'स्विच लगाना');
  const pub = await must('GET', '/categories/electrician/services', {});
  ok('public catalogue returns name_hi', pub.find((s) => s.id === id)?.name_hi === 'स्विच लगाना');
  const sug = await call('GET', `/search/suggest?q=${encodeURIComponent('स्विच')}`, {});
  console.log('suggest', sug.status, JSON.stringify(sug.data).slice(0, 200));
  ok('Hindi search finds the service', sug.status === 200 && JSON.stringify(sug.data).includes(created_name));
  await must('PUT', `/admin/services/${id}`, { token: admin, body: { ...base, name: `E2E Socket ${id}` } });
  r = await svcRow(admin, id);
  ok('rename with Hindi omitted drops the old Hindi (English fallback)', r.name_hi === null && r.name === `E2E Socket ${id}`, JSON.stringify([r.name, r.name_hi]));
  await must('PUT', `/admin/services/${id}`, { token: admin, body: { ...base, name: `E2E Socket ${id}`, nameHi: 'सॉकेट लगाना' } });
  await must('PUT', `/admin/services/${id}`, { token: admin, body: { ...base, name: `E2E Socket ${id}`, nameHi: '   ' } });
  ok('blank Hindi clears', (await svcRow(admin, id)).name_hi === null);
  ok('base price unchanged by Hindi edits', Number((await svcRow(admin, id)).base_price) === 249);
  // categories
  const cats = await must('GET', '/admin/categories', { token: admin });
  const el = cats.find((c) => c.slug === 'electrician');
  await must('PUT', `/admin/categories/${el.id}`, { token: admin, body: { name: el.name, icon: el.icon, description: el.description, displayOrder: el.display_order } });
  const el2 = (await must('GET', '/admin/categories', { token: admin })).find((c) => c.slug === 'electrician');
  ok('category save without Hindi keeps seeded Hindi', el2.name_hi === 'इलेक्ट्रीशियन' && el2.description_hi === el.description_hi);
  ok('category visit fee unchanged', String(el2.base_visit_fee) === String(el.base_visit_fee));
  // plans
  const plans = await must('GET', '/admin/plans', { token: admin });
  const p = plans[0];
  await must('PUT', `/admin/plans/${p.id}`, { token: admin, body: { price: Number(p.price), features: p.features, active: !!p.active } });
  const p2 = (await must('GET', '/admin/plans', { token: admin })).find((x) => x.id === p.id);
  ok('plan save without Hindi keeps Hindi features', p2.features_hi === p.features_hi && p2.name_hi === p.name_hi);
  ok('plan price unchanged', Number(p2.price) === Number(p.price));
  // existing bookings keep their snapshot name; a renamed service shows no Hindi on them
  const fails = results.filter((x) => x[0] === 'FAIL');
  console.log(`${results.length - fails.length}/${results.length} passed`);
})().catch((e) => { console.error('ABORT', e.message); process.exit(1); });
