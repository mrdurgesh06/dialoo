import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import vm from 'node:vm';

test('worker intercepts public static artwork only', async () => {
  const handlers = {};
  const origin = 'https://dialoo.test';
  const source = readFileSync(new URL('../public/sw.js', import.meta.url), 'utf8');
  vm.runInNewContext(source, {
    URL, Request, fetch: async () => new Response('asset'),
    caches: { open: async () => null },
    self: { location: { origin }, addEventListener: (name, listener) => { handlers[name] = listener; } },
  });
  for (const [path, options] of [
    ['/api/media/secret', {}], ['/service-icons/photo.webp?sig=private', {}],
    ['/service-icons/photo.webp', { headers: { Authorization: 'Bearer test' } }],
    ['/admin', {}],
  ]) {
    handlers.fetch({ request: new Request(origin + path, options), respondWith: () => assert.fail(path) });
  }
  let result;
  handlers.fetch({ request: new Request(origin + '/service-icons/plumbing.webp'), respondWith: (response) => { result = response; } });
  assert.equal(await (await result).text(), 'asset');
});
