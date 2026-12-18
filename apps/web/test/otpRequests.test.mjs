import test from 'node:test';
import assert from 'node:assert/strict';
import { cachedOtpConfiguration, oneOtpSubmission } from '../src/shared/otpRequests.js';

test('OTP configuration shares concurrent calls and expires in memory', async () => {
  let now = 0, calls = 0;
  const get = cachedOtpConfiguration(async () => ({ version: ++calls }), { ttl: 10, clock: () => now });
  const first = get();
  assert.equal(first, get());
  assert.equal((await first).version, 1);
  now = 9;
  assert.equal((await get()).version, 1);
  now = 10;
  assert.equal((await get()).version, 2);
});

test('failed OTP config load remains retryable', async () => {
  let calls = 0;
  const get = cachedOtpConfiguration(async () => {
    if (++calls === 1) throw new Error('unavailable');
    return { mode: 'local' };
  });
  await assert.rejects(get(), /unavailable/);
  assert.deepEqual(await get(), { mode: 'local' });
});

test('OTP send coalesces double submits and does not retry failure', async () => {
  let calls = 0;
  const send = oneOtpSubmission(async () => {
    if (++calls === 1) throw new Error('uncertain send');
    return 'ack';
  });
  const first = send('123');
  assert.equal(first, send('123'));
  await assert.rejects(send('456'), /still in progress/);
  await assert.rejects(first, /uncertain/);
  assert.equal(calls, 1);
  assert.equal(await send('123'), 'ack');
  assert.equal(calls, 2);
});
