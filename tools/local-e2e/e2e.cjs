// Local end-to-end journeys against the running local API (127.0.0.1 only) and the disposable dialoo_e2e schema.
// Synthetic accounts only. Never point this at any other host.
const fs = require('fs');
const crypto = require('crypto');
const B = 'http://127.0.0.1:8080/api/v1';
if (!B.startsWith('http://127.0.0.1')) throw new Error('local only');
const ADMIN_PHONE = '9000000001';
// The synthetic local admin is created by the API from ADMIN_PHONE / ADMIN_PASSWORD at start-up. Point DIALOO_E2E_ADMIN_PASSWORD_FILE at a
// file outside the repository that holds that password; it is never printed.
const ADMIN_PW = fs.readFileSync(process.env.DIALOO_E2E_ADMIN_PASSWORD_FILE || (() => { throw new Error('Set DIALOO_E2E_ADMIN_PASSWORD_FILE'); })(), 'utf8').trim();
const results = [];
const ok = (name, cond, detail = '') => { results.push([cond ? 'PASS' : 'FAIL', name, cond ? '' : detail]); if (!cond) console.log('FAIL', name, detail); };
const run = Date.now().toString().slice(-5);
const phone = (n) => `98${run}${String(n).padStart(3, '0')}`;

async function call(method, path, { token, body, lang } = {}) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  if (lang) headers['Accept-Language'] = lang;
  const res = await fetch(B + path, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  let data = null; try { data = await res.json(); } catch { /* empty */ }
  return { status: res.status, data };
}
async function must(method, path, opts, expect = [200, 201]) {
  const r = await call(method, path, opts);
  if (!expect.includes(r.status)) throw new Error(`${method} ${path} -> ${r.status} ${JSON.stringify(r.data)}`);
  return r.data;
}

async function otpLogin(mobile, actor) {
  let cache = {}; try { cache = JSON.parse(fs.readFileSync("user_sessions.json","utf8")); } catch { /* none */ }
  const k = mobile + ":" + actor;
  if (cache[k] && (await call("GET","/auth/me",{token:cache[k]})).status === 200) return cache[k];
  const issued = await must('POST', '/auth/otp/request', { body: { mobile } });
  const out = await must('POST', '/auth/otp/verify', { body: { mobile, otp: issued.devOtp, actor, acceptedTerms: true } });
  cache[k] = out.accessToken || out.token; fs.writeFileSync("user_sessions.json", JSON.stringify(cache)); return cache[k];
}

async function adminLogin() {
  try { const c = JSON.parse(fs.readFileSync("admin_session.json","utf8")); if ((await call("GET","/admin/auth/me",{token:c.t})).status===200) return c.t; } catch { /* sign in */ }
  const step = await must('POST', '/admin/auth/login', { body: { identifier: ADMIN_PHONE, password: ADMIN_PW } });
  const out = step.mfaToken ? await must('POST', '/admin/auth/verify', { body: { mfaToken: step.mfaToken, otp: step.devOtp } }) : step;
  const t = out.accessToken || out.token; fs.writeFileSync("admin_session.json", JSON.stringify({t})); return t;
}

module.exports = { call, must, otpLogin, adminLogin, ok, results, phone, crypto };

if (require.main === module) {
  (async () => {
    const admin = await adminLogin();
    ok('admin signs in with password + OTP', !!admin);
    const me = await call('GET', '/admin/auth/me', { token: admin });
    console.log('admin me', me.status, JSON.stringify(me.data).slice(0, 200));
  })().catch((e) => { console.error(e.message); process.exit(1); });
}
