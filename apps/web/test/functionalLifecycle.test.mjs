import test from 'node:test';
import assert from 'node:assert/strict';
import { scopedRead } from '../src/shared/scopedRead.js';
import { evaluateRevenueDraft, revenueProjection } from '../src/shared/revenueProjection.js';

test('overlapping reads share work and switching accounts drops stale success', async () => {
  let resolve;
  let calls = 0;
  let current = true;
  const results = [];
  const scope = scopedRead(() => {
    calls++;
    return new Promise((done) => { resolve = done; });
  }, { current: () => current, apply: (value) => results.push(value) });
  const first = scope.run();
  assert.equal(first, scope.run());
  await Promise.resolve();
  current = false;
  resolve({ old: true });
  assert.equal(await first, null);
  assert.deepEqual(results, []);
  assert.equal(calls, 1);
});

test('closing a feed aborts its read without emitting a late error', async () => {
  let signal;
  const scope = scopedRead((abort) => {
    signal = abort;
    return new Promise((_, reject) => abort.addEventListener('abort', () => reject(new Error('abort'))));
  }, { fail: () => assert.fail('closed feed emitted an error') });
  const request = scope.run();
  await Promise.resolve();
  scope.close();
  assert.equal(signal.aborted, true);
  assert.equal(await request, null);
});

test('inactive revenue proposals project UTC dates and no unscheduled dates', () => {
  assert.equal(revenueProjection({}), null);
  assert.deepEqual(revenueProjection({ proposed_effective_from: '2026-12-20T10:00:00',
    validity_days: 30, grace_days: 3, reminder_days: 5, renewal_enabled: true }), {
    expiry: '2027-01-19', graceEnds: '2027-01-22', reminder: '2027-01-14', renewal: '2027-01-19',
  });
});

test('OTP timing records a fixed stage name on failure without retrying', async () => {
  const { timeOtpStage } = await import('../src/shared/otpRequests.js');
  const label = 'dialoo.test.otp.stage';
  let attempts = 0;
  try {
    await assert.rejects(timeOtpStage(label, async () => {
      attempts++;
      throw new Error('test failure');
    }), /test failure/);
    assert.equal(attempts, 1);
    const [entry] = performance.getEntriesByName(label);
    assert.equal(entry.entryType, 'measure');
    assert.equal(entry.detail, null);
  } finally { performance.clearMeasures(label); }
});

test('inactive revenue simulation uses UTC boundaries for reminders, validity and grace', () => {
  const draft = { mode: 'HYBRID', proposed_effective_from: '2026-12-20T10:00:00',
    validity_days: 2, grace_days: 1, reminder_days: 1, renewal_enabled: true };
  const at = (time) => evaluateRevenueDraft(draft, Date.parse(time));
  assert.equal(at('2026-12-20T09:59:59Z').phase, 'SCHEDULED');
  assert.deepEqual(at('2026-12-21T10:00:00Z'), { phase: 'VALID', reminderEligible: true, renewalEligible: true });
  assert.deepEqual(at('2026-12-22T10:00:00Z'), { phase: 'GRACE', reminderEligible: false, renewalEligible: true });
  assert.deepEqual(at('2026-12-23T10:00:00Z'), { phase: 'EXPIRED', reminderEligible: false, renewalEligible: false });
});

test('inactive simulation rejects incompatible lead days and keeps FREE ineligible', () => {
  const draft = { mode: 'FREE', proposed_effective_from: '2026-12-20T10:00:00Z',
    validity_days: 1, grace_days: 0, reminder_days: 1, renewal_enabled: true };
  const now = Date.parse('2026-12-20T10:00:00Z');
  assert.deepEqual(evaluateRevenueDraft(draft, now),
    { phase: 'VALID', reminderEligible: false, renewalEligible: false });
  assert.equal(evaluateRevenueDraft({ ...draft, reminder_days: 2 }, now), null);
});
