import test from 'node:test';
import assert from 'node:assert/strict';
import { offlineCatalogPolicy, offlineCatalogRows, readOfflineCatalog } from '../src/shared/publicCatalogCache.js';

test('only explicit catalog metadata routes are eligible for persistence', () => {
  for (const path of ['/auth/otp/config', '/bookings', '/provider/me', '/banners', '/media/private']) {
    assert.equal(offlineCatalogPolicy(path), null);
  }
  assert.deepEqual(offlineCatalogRows([{ id: 1, name: 'Repair', base_price: 123, available: true }],
    offlineCatalogPolicy('/categories/repair/services')), [{ id: 1, name: 'Repair' }]);
});

test('invalid, future-dated and stale cache entries are ignored', () => {
  const now = 100_000_000;
  assert.equal(readOfflineCatalog({ t: 0, data: [] }, now), null);
  assert.equal(readOfflineCatalog({ t: now + 1, data: [] }, now), null);
  assert.equal(readOfflineCatalog({ t: now, data: {} }, now), null);
  assert.deepEqual(readOfflineCatalog({ t: now, data: [] }, now), []);
});
