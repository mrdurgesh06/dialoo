import { localError } from './localError.js';
// Session-memory only. A rejected load is never cached as a valid configuration.
export function cachedOtpConfiguration(load, { ttl = 60_000, clock = Date.now } = {}) {
  let cached;
  let expiresAt = 0;
  let inflight;
  return () => {
    if (cached && clock() < expiresAt) return Promise.resolve(cached);
    if (inflight) return inflight;
    inflight = Promise.resolve().then(load).then((value) => {
      cached = value;
      expiresAt = clock() + ttl;
      return value;
    }).finally(() => { inflight = undefined; });
    return inflight;
  };
}

// Only deduplicate overlapping clicks. A later, explicit request can still resend.
export function oneOtpSubmission(send) {
  let key;
  let inflight;
  return (mobile) => {
    if (inflight) {
      return key === mobile ? inflight : Promise.reject(new Error(localError('An OTP request is still in progress.')));
    }
    key = mobile;
    inflight = Promise.resolve().then(() => send(mobile)).finally(() => {
      key = undefined;
      inflight = undefined;
    });
    return inflight;
  };
}

// Fixed labels only. User input and credentials never enter the Performance timeline.
export async function timeOtpStage(label, operation) {
  const clock = globalThis.performance;
  const start = clock?.now();
  try { return await operation(); }
  finally {
    if (start != null) {
      try { clock.measure(label, { start, end: clock.now() }); } catch { /* Optional instrumentation. */ }
    }
  }
}
