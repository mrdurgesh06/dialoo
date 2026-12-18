import test from 'node:test';
import assert from 'node:assert/strict';
import { collectPublicArtwork, readPublicBanners, writePublicBanners } from '../src/shared/publicBannerCache.js';

function storage() {
  const entries = new Map();
  return { getItem: (k) => entries.get(k), setItem: (k,v) => entries.set(k,v), removeItem: (k) => entries.delete(k) };
}

test('banner metadata persistence excludes signed links and separates languages', () => {
  const disk = storage();
  const now = 1000;
  writePublicBanners(disk, 'en', [
    { id: 1, title: 'Deal', mobile_image_url: 'https://private.test/?sig=secret',
      presentation: { action: 'LINK', target: 'https://private.test/?sig=secret' } },
    { id: 2, title: 'Image', presentation: { mode: 'IMAGE_ONLY' } },
  ], now);
  assert.deepEqual(readPublicBanners(disk, 'en', now), [{ id: 1, title: 'Deal', presentation: { action: 'NONE' } }]);
  assert.deepEqual(readPublicBanners(disk, 'hi', now), []);
  assert.deepEqual(readPublicBanners(disk, 'en', now + 300001), []);
});

test('expired campaigns and corrupt cache entries are dropped', () => {
  const disk = storage();
  const now = Date.parse('2026-12-06T10:00:00Z');
  writePublicBanners(disk, 'en', [{ id: 1, title: 'Deal', expires_at_utc: '2026-12-06T10:01:00Z' }], now);
  assert.deepEqual(readPublicBanners(disk, 'en', now + 60_000), []);
  disk.setItem('dialoo.public.banners.web.v1.en', '{');
  assert.deepEqual(readPublicBanners(disk, 'en', now), []);
  assert.equal(disk.getItem('dialoo.public.banners.web.v1.en'), undefined);
});

test('older revisions and other audiences cannot seed current public banners', () => {
  const disk = storage();
  const raw = JSON.stringify({ savedAt: 1000, rows: [{ id: 1, title: 'Other audience' }] });
  disk.setItem('dialoo.public.banners.app.v1.en', raw);
  disk.setItem('dialoo.public.banners.web.v0.en', raw);
  assert.deepEqual(readPublicBanners(disk, 'en', 1000), []);
});

test('offline artwork requires explicit publication and matching version', async () => {
  const version = '12345678-1234-1234-1234-123456789abc.png';
  const bytes = 'data:image/png;base64,YQ==';
  const row = { id: 1, title: 'Campaign', desktop_artwork_version: version,
    presentation: { publicArtwork: true, mode: 'IMAGE_ONLY' } };
  const prepared = await collectPublicArtwork([row], [], async () => ({ version, data: bytes }));
  const disk = storage();
  writePublicBanners(disk, 'en', prepared, 1000);
  const saved = readPublicBanners(disk, 'en', 1000);
  assert.equal(saved[0].offline_artwork, bytes);
  assert.equal(saved[0].presentation.action, 'NONE');
  const newer = { ...row, desktop_artwork_version: '22345678-1234-1234-1234-123456789abc.png' };
  const mismatch = await collectPublicArtwork([newer], saved, async () => ({ version, data: bytes }));
  assert.equal(mismatch[0].offline_artwork, undefined);
  const disabled = await collectPublicArtwork([{ ...row, presentation: {} }], saved, () => assert.fail());
  assert.equal(disabled[0].offline_artwork, undefined);
});
