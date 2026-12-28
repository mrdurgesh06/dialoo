import { offlineCatalogPolicy, offlineCatalogRows, readOfflineCatalog } from './publicCatalogCache.js';
import { localError } from './localError.js';
import { cachedOtpConfiguration, oneOtpSubmission, timeOtpStage } from './otpRequests.js';
const API_BASE = import.meta.env.VITE_API_BASE_URL || 'http://localhost:8080/api/v1';

/* ---------- customer / provider session (OTP login, refresh tokens) ---------- */
export function getToken() { return localStorage.getItem('dialoo-token'); }
export function setToken(token) { if (token) localStorage.setItem('dialoo-token', token); else localStorage.removeItem('dialoo-token'); }
export function getRefreshToken() { return localStorage.getItem('dialoo-refresh'); }
let sessionVersion = 0;
export const getSessionVersion = () => sessionVersion;
export function setSession(r, { refreshed = false } = {}) {
  if (!refreshed) sessionVersion++;
  setToken(r && r.token);
  if (r && r.refreshToken) localStorage.setItem('dialoo-refresh', r.refreshToken);
  else if (!r) localStorage.removeItem('dialoo-refresh');
  if (!refreshed) window.dispatchEvent(new Event('dialoo-session-changed'));
}

/* ---------- admin session: separate store, sessionStorage (dies with the tab), never refreshed silently ---------- */
export const adminSession = {
  get: () => sessionStorage.getItem('dialoo-admin-token'),
  set: (t) => (t ? sessionStorage.setItem('dialoo-admin-token', t) : sessionStorage.removeItem('dialoo-admin-token')),
};

/* ---------- offline cache: GET responses are saved so the app still shows data without internet ---------- */
const CP = 'dialoo-cache:';
const ckey = (path) => `${CP}public:web:v2:${document.documentElement.lang === 'hi' ? 'hi' : 'en'}:${API_BASE}:${path}`;
function cacheGet(k) {
  try { return JSON.parse(localStorage.getItem(k)); }
  catch { try { localStorage.removeItem(k); } catch { /* unavailable */ } return null; }
}
function cachePrune(keep = 70) {
  try {
    const rows = []; for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); if (k && k.startsWith(CP)) { const v = cacheGet(k); rows.push([k, v ? v.t : 0]); } }
    rows.sort((a, b) => a[1] - b[1]).slice(0, Math.max(0, rows.length - keep)).forEach(([k]) => localStorage.removeItem(k));
  } catch { /* ignore */ }
}
function cachePut(k, data) {
  try { const str = JSON.stringify({ t: Date.now(), data }); if (str.length > 300000) return; localStorage.setItem(k, str); cachePrune(); }
  catch { cachePrune(20); }
}
/** Remove everything cached for a signed-in user (call on login / logout so data never leaks between accounts). */
export function clearAuthCache() {
  try { const del = []; for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); if (k && k.startsWith(`${CP}a:`)) del.push(k); } del.forEach((k) => localStorage.removeItem(k)); } catch { /* ignore */ }
}
// Purge entries written by the old broad cache, including any signed-in responses.
clearAuthCache();
let servingOffline = false;
const markOffline = () => { servingOffline = true; window.dispatchEvent(new Event('dialoo-offline')); };
const markOnline = () => { if (servingOffline) { servingOffline = false; window.dispatchEvent(new Event('dialoo-online')); } };

let refreshing = null;
async function refreshSession() {
  if (!getRefreshToken()) return false;
  if (!refreshing) {
    const version = getSessionVersion();
    refreshing = fetch(`${API_BASE}/auth/refresh`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ refreshToken: getRefreshToken() }) })
      .then(async (r) => {
        if (version !== getSessionVersion()) return false;
        if ([400, 401, 403].includes(r.status)) {
          setSession(null);
          clearAuthCache();
          return false;
        }
        if (!r.ok) return false;
        const session = await r.json();
        if (version !== getSessionVersion() || !session?.token || !session?.refreshToken) return false;
        setSession(session, { refreshed: true });
        return true;
      })
      .catch(() => false)
      .finally(() => { refreshing = null; });
  }
  return refreshing;
}

async function send(path, { method, body, auth, admin, signal }) {
  const multipart = body instanceof FormData;
  const headers = multipart ? {} : { 'Content-Type': 'application/json' };
  const token = admin ? adminSession.get() : auth ? getToken() : null;
  if (token) headers.Authorization = `Bearer ${token}`;
  // Customer and Partner errors come back with a reviewed Hindi `localizedError`; the admin console stays English.
  headers['Accept-Language'] = !admin && document.documentElement.lang === 'hi' ? 'hi-IN,hi;q=0.9,en;q=0.5' : 'en-IN,en;q=0.9';
  return fetch(`${API_BASE}${path}`, { method, headers, signal, body: multipart || body === undefined ? body : JSON.stringify(body) });
}

export async function api(path, { method = 'GET', body, auth = true, admin = false, signal, cache = true } = {}) {
  let response;
  const version = getSessionVersion();
  const catalogFields = cache && method === 'GET' && !admin && !auth ? offlineCatalogPolicy(path) : null;
  const key = catalogFields ? ckey(path) : null;
  try { response = await send(path, { method, body, auth, admin, signal }); }
  catch (error) {
    if (signal?.aborted) throw error;
    const hit = key ? readOfflineCatalog(cacheGet(key)) : null;
    if (hit) { markOffline(); return hit; }
    const e = new Error(localError(method === 'GET' ? 'No internet connection. Please connect and try again.' : 'You are offline. Please connect to the internet and try again.')); e.network = true; throw e;
  }
  if (response.status === 401 && auth && !admin && version === getSessionVersion() &&
      (await refreshSession()) && version === getSessionVersion()) response = await send(path, { method, body, auth, admin, signal });
  const data = await response.json().catch(() => ({ error: 'Unexpected server response', localizedError: localError('Unexpected server response') }));
  if (response.ok) {
    markOnline();
    if (key) {
      if (/(?:^|,)\s*no-store(?:\s*,|$)/i.test(response.headers?.get('Cache-Control') || '')) {
        try { localStorage.removeItem(key); } catch { /* storage may be unavailable */ }
      } else {
        const offline = offlineCatalogRows(data, catalogFields);
        if (offline) cachePut(key, offline);
      }
    }
  }
  if (!response.ok) {
    if (response.status === 401 && admin) { adminSession.set(null); window.dispatchEvent(new Event('dialoo-admin-expired')); }
    const e = new Error(data.localizedError || data.error || localError('Request failed. Please try again.'));
    e.code = data.error; e.authCode = data.code; e.status = response.status; e.retryAfter = data.retryAfterSeconds; e.fields = data.fields;
    // A legacy account must finish registration (name + password) before anything else works.
    if (data.code === 'PROFILE_INCOMPLETE' && !admin) window.dispatchEvent(new Event('dialoo-profile-incomplete'));
    throw e;
  }
  return data;
}

const qs = (p = {}) => { const u = new URLSearchParams(); Object.entries(p).forEach(([k, v]) => { if (v !== undefined && v !== null && v !== '') u.set(k, v); }); const s = u.toString(); return s ? `?${s}` : ''; };

// OTP login runs either through our own SMS sender ("local") or the MSG91 OTP widget; the server decides.
const otpConfig = cachedOtpConfiguration(async () => {
  const cfg = await timeOtpStage('dialoo.web.otp.config', () => api('/auth/otp/config?platform=web', { auth: false, cache: false }));
  if (cfg.mode !== 'local' && (cfg.mode !== 'msg91-widget' || !cfg.widgetId || !cfg.tokenAuth)) {
    throw new Error(localError('OTP setup is unavailable. Please try again.'));
  }
  return cfg;
});
export { otpConfig as getOtpConfig };

function uploadForm(file) {
  const body = new FormData();
  body.append('file', file);
  return body;
}

export const featureMediaApi = {
  config: (purpose) => api(`/media-drafts/${purpose}`, { cache: false }),
  upload: (purpose, file, signal, bookingId) => api(`/media-drafts/${purpose}${qs({bookingId})}`, { method: 'POST', body: uploadForm(file), signal }),
  discard: (purpose, id) => api(`/media-drafts/${purpose}/${id}`, { method: 'DELETE' }),
};

export const scheduleApi = {
  mine: () => api('/provider/schedule', { cache: false }),
  save: (days) => api('/provider/schedule', { method: 'PUT', body: { days } }),
  published: (id) => api(`/providers/${id}/schedule`, { auth: false }),
};

export const portfolioApi = {
  publicList: (provider) => api(`/providers/${provider}/portfolio`, { auth: false, cache: false }),
  mine: () => api('/provider/portfolio', { cache: false }),
  save: (id, body) => api(id ? `/provider/portfolio/${id}` : '/provider/portfolio', { method: id ? 'PUT' : 'POST', body }),
  remove: (id) => api(`/provider/portfolio/${id}`, { method: 'DELETE' }),
};

export const reviewMediaApi = {
  mine: (booking) => api(`/bookings/${booking}/my-review`, { cache: false }),
  edit: (id, body) => api(`/reviews/${id}`, { method: 'PUT', body }),
  assigned: (page) => api(`/provider/reviews${qs({ page })}`, { cache: false }),
  reply: (id, response) => api(`/reviews/${id}/reply`, { method: 'POST', body: { response } }),
};

export const complaintApi = {
  attach: (id, drafts) => api(`/complaints/${id}/evidence`, { method: 'POST', body: { drafts } }),
  list: (bookingId) => api(`/bookings/${bookingId}/complaints`, { cache: false }),
  create: (bookingId, body) => api(`/bookings/${bookingId}/complaints`, { method: 'POST', body }),
  detail: (id) => api(`/complaints/${id}`, { cache: false }),
  reply: (id, note) => api(`/complaints/${id}/messages`, { method: 'POST', body: { note } }),
};

async function saveAppearance(path, method, body) {
  const appearance = await api(path, { method, body, cache: false });
  clearAuthCache();
  return appearance;
}

export const profileApi = {
  requestMobileChange: (mobile) => api('/profile/mobile-change/request', { method: 'POST', body: { mobile } }),
  verifyMobileChange: (body) => api('/profile/mobile-change/verify', { method: 'POST', body }),
  publishPhoto: (published) => saveAppearance('/profile/appearance/visibility', 'PUT', { published }),
  appearance: () => api('/profile/appearance', { cache: false }),
  avatars: () => api('/profile/avatars', { cache: false }),
  chooseAvatar: (avatarId) => saveAppearance('/profile/appearance/avatar', 'PUT', { avatarId }),
  uploadPhoto: (file) => saveAppearance('/profile/appearance/photo', 'PUT', uploadForm(file)),
  removePhoto: () => saveAppearance('/profile/appearance/photo', 'DELETE'),
  deleteAccount: () => api('/profile/delete-account', { method: 'POST', body: { confirm: 'DELETE' } }),
};

export const authApi = {
  // Create Account: details -> REGISTRATION OTP -> account. Nothing is created before the OTP is verified.
  registerStart: async (body) => {
    const r = await api('/auth/register/start', { method: 'POST', body, auth: false });
    if (r.otpMode === 'msg91-widget') { const cfg = await otpConfig(); const { msg91Send } = await import('./msg91.js'); await msg91Send(cfg, r.mobile); }
    return r;
  },
  registerResend: async (registrationId, mobile) => {
    const r = await api('/auth/register/resend', { method: 'POST', body: { registrationId }, auth: false });
    if (r.otpMode === 'msg91-widget') { const cfg = await otpConfig(); const { msg91Send } = await import('./msg91.js'); await msg91Send(cfg, mobile); }
    return r;
  },
  registerStatus: (registrationId) => api('/auth/register/status', { method: 'POST', body: { registrationId }, auth: false }),
  registerVerify: async (registrationId, otp) => {
    const cfg = await otpConfig(); let body = { registrationId, otp };
    if (cfg.mode === 'msg91-widget') { const { msg91Verify } = await import('./msg91.js'); body = { registrationId, accessToken: await msg91Verify(cfg, otp) }; }
    const r = await api('/auth/register/verify', { method: 'POST', body, auth: false });
    clearAuthCache(); setSession(r); return r;
  },
  completeProfile: (body) => api('/auth/complete-profile', { method: 'POST', body }),
  login: async (body) => { const r = await api('/auth/login', { method: 'POST', body: { acceptedTerms: true, ...body }, auth: false }); clearAuthCache(); setSession(r); return r; },
  requestOtp: oneOtpSubmission((mobile) => timeOtpStage('dialoo.web.otp.ack', async () => {
    const r = await api('/auth/otp/request', { method: 'POST', body: { mobile, purpose: 'LOGIN' }, auth: false });
    if (r.otpMode === 'msg91-widget') { const cfg = await otpConfig(); const { msg91Send } = await import('./msg91.js'); await msg91Send(cfg, mobile); }
    return r;
  })),
  // With the MSG91 widget on, the reset code is sent and checked by the same widget as login; the server re-verifies its token.
  requestPasswordReset: async (mobile) => {
    const cfg = await otpConfig();
    if (cfg.mode === 'msg91-widget') { const { msg91Send } = await import('./msg91.js'); await msg91Send(cfg, mobile); return { message: 'OTP sent', expiresInSeconds: 300, resendInSeconds: 30 }; }
    return api('/auth/password/forgot/request', { method: 'POST', body: { mobile }, auth: false });
  },
  resetPassword: async (mobile, otp, newPassword) => {
    const cfg = await otpConfig();
    if (cfg.mode === 'msg91-widget') { const { msg91Verify } = await import('./msg91.js'); const accessToken = await msg91Verify(cfg, otp); return api('/auth/password/forgot/widget-reset', { method: 'POST', body: { accessToken, newPassword }, auth: false }); }
    return api('/auth/password/forgot/reset', { method: 'POST', body: { mobile, otp, newPassword }, auth: false });
  },
  // `actor` is the side the person chose on the login screen: 'CUSTOMER' or 'PROVIDER' (Dialoo Partner). The server binds the whole session to it.
  verifyOtp: (mobile, otp, actor = 'CUSTOMER') => timeOtpStage('dialoo.web.otp.verify', async () => {
    const cfg = await otpConfig(); let r; const acceptedTerms = true;
    if (cfg.mode === 'msg91-widget') { const { msg91Verify } = await import('./msg91.js'); const accessToken = await msg91Verify(cfg, otp); r = await api('/auth/otp/widget-verify', { method: 'POST', body: { accessToken, actor, acceptedTerms }, auth: false }); }
    else r = await api('/auth/otp/verify', { method: 'POST', body: { mobile, otp, actor, acceptedTerms }, auth: false });
    clearAuthCache(); setSession(r); return r;
  }),
  me: () => api('/auth/me'),
  updateMe: (body) => api('/auth/me', { method: 'PATCH', body }),
  logout: async () => { const rt = getRefreshToken(); try { await api('/auth/logout', { method: 'POST', body: { refreshToken: rt }, auth: false }); } catch { /* ignore */ } setSession(null); clearAuthCache(); },
};

export const catalogApi = {
  categories: () => api('/categories', { auth: false }),
  services: (slug) => api(`/categories/${slug}/services`, { auth: false }),
  cities: () => api('/cities', { auth: false }),
  banners: () => api('/banners?platform=WEB', { auth: false, cache: false }),
  coupons: () => api('/coupons/available', { auth: false }),
  suggest: (q) => api(`/search/suggest${qs({ q })}`, { auth: false }),
  providers: (p) => api(`/providers${qs(p)}`, { auth: false }),
  provider: (id) => api(`/providers/${id}`, { auth: false }),
  providerSummaries: (ids) => ids.length ? api(`/providers/summaries${qs({ ids: ids.join(',') })}`, { auth: false, cache: false }) : Promise.resolve([]),
  plans: () => api('/subscription-plans', { auth: false }),
  flags: () => api('/feature-flags', { auth: false }),
};

export const geoApi = {
  reverse: (lat, lng) => api(`/geo/reverse?lat=${lat}&lng=${lng}`, { auth: false }),
  // SERVICEABLE | OUTSIDE_COVERAGE | CATEGORY_UNAVAILABLE | NO_PARTNERS_AVAILABLE (public: guests browse too)
  serviceability: (lat, lng, categorySlug) => api(`/serviceability${qs({ lat, lng, categorySlug })}`, { auth: false }),
};

export const customerApi = {
  preview: (body) => api('/checkout/preview', { method: 'POST', body }),
  bookingPhotoConfig: () => api('/me/booking-photo-drafts/config', { cache: false }),
  uploadBookingPhoto: (file, signal) => {
    const body = new FormData();
    body.append('file', file);
    return api('/me/booking-photo-drafts', { method: 'POST', body, signal });
  },
  discardBookingPhoto: (id) => api(`/me/booking-photo-drafts/${id}`, { method: 'DELETE' }),
  bookingPhotos: (id, options) => api(`/bookings/${id}/photos`, { cache: false, ...options }),
  book: (body) => api('/bookings', { method: 'POST', body }),
  bookings: () => api('/bookings'),
  booking: (id) => api(`/bookings/${id}`),
  tracking: (id, signal) => api(`/bookings/${id}/tracking`, { signal, cache: false }),
  trackingStart: (id) => api(`/bookings/${id}/tracking/start`, { method: 'POST' }),
  trackingArrive: (id, manual = false) => api(`/bookings/${id}/tracking/arrive${manual ? '?manual=true' : ''}`, { method: 'POST' }),
  trackingStop: (id) => api(`/bookings/${id}/tracking/stop`, { method: 'POST' }),
  sendLocation: (id, body) => api(`/bookings/${id}/tracking/location`, { method: 'POST', body }),
  trackingConfig: () => api('/tracking/config'),
  nearby: (p) => api(`/partners/nearby?${new URLSearchParams(Object.fromEntries(Object.entries(p).filter(([, v]) => v != null && v !== '')))}`),
  addAddress: (body) => api('/me/addresses', { method: 'POST', body }),
  updateAddress: (id, body) => api(`/me/addresses/${id}`, { method: 'PUT', body }),
  setStatus: (id, body) => api(`/bookings/${id}/status`, { method: 'PATCH', body }),
  messages: (id) => api(`/bookings/${id}/messages`),
  sendMessage: (id, body) => api(`/bookings/${id}/messages`, { method: 'POST', body: { body } }),
  review: (body) => api('/reviews', { method: 'POST', body }),
  favourites: () => api('/me/favourites'),
  addFav: (id) => api(`/me/favourites/${id}`, { method: 'POST' }),
  removeFav: (id) => api(`/me/favourites/${id}`, { method: 'DELETE' }),
  addresses: () => api('/me/addresses'),
  deleteAddress: (id) => api(`/me/addresses/${id}`, { method: 'DELETE' }),
  setDefault: (id) => api(`/me/addresses/${id}/default`, { method: 'POST' }),
  serviceLocation: () => api('/me/service-location'),
  saveServiceLocation: (body) => api('/me/service-location', { method: 'PUT', body }),
  clearServiceLocation: () => api('/me/service-location', { method: 'DELETE' }),
  emergency: (body) => api('/emergencies', { method: 'POST', body }),
  rentals: (p) => api(`/rentals${qs(p)}`, { auth: false }),
  createRental: (body) => api('/rentals', { method: 'POST', body }),
  projects: (p) => api(`/projects${qs(p)}`, { auth: false }),
  createProject: (body) => api('/projects', { method: 'POST', body }),
};

export const notificationApi = {
  list: (page = 0, size = 20) => api(`/notifications${qs({ page, size })}`),
  unread: () => api('/notifications/unread-count'),
  read: (id) => api(`/notifications/${id}/read`, { method: 'PATCH' }),
  readAll: () => api('/notifications/read-all', { method: 'POST' }),
};

export const providerApi = {
  locationPolicies: (id) => api(`/provider/service-pricing/${id}/location-policies`,{cache:false}),
  priceExceptionHistory: (id) => api(`/provider/service-pricing/${id}/exceptions`, { cache:false }),
  requestPriceException: (id, body) => api(`/provider/service-pricing/${id}/exceptions`, { method: 'POST', body }),
  servicePricing: () => api('/provider/service-pricing', { cache: false }),
  saveServicePricing: (id, body) => api(`/provider/service-pricing/${id}`, { method: 'PUT', body }),
  apply: (body) => api('/providers/apply', { method: 'POST', body }),
  removeServicePricing: (id) => api(`/provider/service-pricing/${id}`, { method: 'DELETE' }),
  onboarding: () => api('/provider/onboarding', { cache: false }),
  saveOnboarding: (step, data) => api('/provider/onboarding', { method: 'PUT', body: { step, data } }),
  discardOnboarding: () => api('/provider/onboarding', { method: 'DELETE' }),
  catalog: (categoryIds) => api(`/provider/catalog${qs({ categoryIds: categoryIds.join(',') })}`, { cache: false }),
  categories: () => api('/provider/categories', { cache: false }),
  saveCategories: (categoryIds, primaryCategoryId) => api('/provider/categories', { method: 'PUT', body: { categoryIds, primaryCategoryId } }),
  me: () => api('/provider/me'),
  update: (body) => api('/provider/me', { method: 'PATCH', body }),
  summary: () => api('/provider/summary'),
  bookings: (status) => api(`/provider/bookings${qs({ status })}`),
  setAvailability: (availableNow) => api('/provider/availability', { method: 'PATCH', body: { availableNow } }),
  subscription: () => api('/provider/subscription'),
  choosePlan: (planId) => api('/provider/subscription', { method: 'POST', body: { planId } }),
  workPhotoConfig: () => api('/provider/work-photos/config', { cache: false }),
  uploadWorkPhoto: (id, purpose, file, signal) => {
    const body = new FormData();
    body.append('file', file);
    return api(`/provider/bookings/${id}/work-photos/${purpose}`, { method: 'POST', body, signal });
  },
  paymentReceived: (id, method) => api(`/bookings/${id}/payment-received`, { method: 'POST', body: method ? { method } : undefined }),
  sendPresence: (body) => api('/provider/location', { method: 'POST', body }),
  presenceStatus: () => api('/provider/location/status'),
};

/* ---------- admin (own token, own notification feed) ---------- */
const A = (path, opts = {}) => api(`/admin${path}`, { ...opts, admin: true });
export const adminApi = {
  evidenceUsage: () => A('/revenue-configuration/usage'),
  taxEligibility: (id) => A(`/providers/${id}/tax-eligibility`),
  saveTaxEligibility: (id,body) => A(`/providers/${id}/tax-eligibility`,{method:'POST',body}),
  revenueConfiguration: () => A('/revenue-configuration'),
  saveRevenueConfiguration: (body) => A('/revenue-configuration',{method:'POST',body}),
  locationPolicies: (id) => A(`/services/${id}/location-pricing`),
  addLocationPolicy: (id,body) => A(`/services/${id}/location-pricing`,{method:'POST',body}),
  reviewedPriceExceptions: () => A('/service-price-exceptions/history'),
  priceExceptions: () => A('/service-price-exceptions'),
  reviewPriceException: (id, approved, reason) => A(`/service-price-exceptions/${id}`, { method: 'PUT', body: { approved, reason } }),
  saveServicePolicy: (id, body) => A(`/services/${id}/pricing`, { method: 'PUT', body }),
  mediaLibrary: (filter) => A(`/media-library${qs(filter)}`),
  retireMediaOrphan: (kind, id) => A(`/media-library/orphans/${kind === 'ORPHAN' ? '' : `${kind}/`}${encodeURIComponent(id)}`, { method: 'DELETE' }),
  setMediaVisibility: (kind, id, active) => A(`/media-library/${kind}/${id}/visibility`, { method: 'PUT', body: { active } }),
  editMediaMetadata: (kind, id, body) => A(`/media-library/${kind}/${encodeURIComponent(id)}/metadata`, { method: 'PUT', body }),
  replacePortfolioMedia: (id, file) => A(`/media-library/portfolio/${encodeURIComponent(id)}/file`, { method: 'PUT', body: uploadForm(file) }),
  setCatalogMediaHold: (ids, hold) => A('/media-library/catalog-retention', { method: 'PUT', body: { ids, hold } }),
  setComplaintEvidenceHold: (ids, hold) => A('/media-library/complaint-retention', { method: 'PUT', body: { ids, hold } }),
  portfolio: (filter) => A(`/portfolio${qs(filter)}`),
  moderatePortfolio: (id, moderation) => A(`/portfolio/${id}`, { method: 'PUT', body: { moderation } }),
  reviews: (filter) => A(`/reviews${qs(filter)}`),
  moderateReview: (id, status) => A(`/reviews/${id}`, { method: 'PUT', body: { status } }),
  complaints: (filter) => A(`/complaints${qs(filter)}`),
  complaint: (id) => A(`/complaints/${id}`),
  updateComplaint: (id, body) => A(`/complaints/${id}`, { method: 'PUT', body }),
  replyComplaint: (id, body) => A(`/complaints/${id}/messages`, { method: 'POST', body }),
  avatars: () => A('/avatars'),
  createAvatar: (avatar, file) => {
    const body = uploadForm(file);
    body.append('avatar', new Blob([JSON.stringify(avatar)], { type: 'application/json' }));
    return A('/avatars', { method: 'POST', body });
  },
  editAvatar: (id, body) => A(`/avatars/${id}`, { method: 'PUT', body }),
  replaceAvatar: (id, file) => A(`/avatars/${id}/image`, { method: 'PUT', body: uploadForm(file) }),

  trackingSummary: () => A('/tracking/summary'),
  trackingSessions: (p = {}) => A(`/tracking/sessions${qs(p)}`),
  trackingPartners: (p = {}) => A(`/tracking/partners${qs(p)}`),
  trackingDetail: (bookingId) => A(`/tracking/sessions/${bookingId}`),
  login: (identifier, password) => api('/admin/auth/login', { method: 'POST', body: { identifier, password }, auth: false }),
  verifyWidget: (mfaToken, accessToken) => api('/admin/auth/verify-widget', { method: 'POST', body: { mfaToken, accessToken }, auth: false }),
  verify: (mfaToken, otp) => api('/admin/auth/verify', { method: 'POST', body: { mfaToken, otp }, auth: false }),
  forgot: (identifier) => api('/admin/auth/forgot', { method: 'POST', body: { identifier }, auth: false }),
  resetPassword: (resetToken, otp, newPassword) => api('/admin/auth/reset', { method: 'POST', body: { resetToken, otp, newPassword }, auth: false }),
  changeInitial: (changeToken, newPassword) => api('/admin/auth/change-initial', { method: 'POST', body: { changeToken, newPassword }, auth: false }),
  me: () => A('/auth/me'),
  extend: () => A('/auth/extend', { method: 'POST' }),
  logout: () => A('/auth/logout', { method: 'POST' }),
  dashboard: () => A('/dashboard'),
  bookings: (p) => A(`/bookings${qs(p)}`),
  booking: (id) => A(`/bookings/${id}`),
  bookingPhotos: (id, options) => A(`/bookings/${id}/photos`, options),
  cancelBooking: (id, reason) => A(`/bookings/${id}/cancel`, { method: 'POST', body: { reason } }),
  providers: (p) => A(`/providers${qs(p)}`),
  providerStatus: (id, status, note) => A(`/providers/${id}/status`, { method: 'PATCH', body: { status, note } }),
  providerOfferings: (id) => A(`/providers/${id}/offerings`),
  providerCategoryStatus: (id, categoryId, body) => A(`/providers/${id}/categories/${categoryId}`, { method: 'PATCH', body }),
  reviewOffering: (id, serviceId, body) => A(`/providers/${id}/offerings/${serviceId}`, { method: 'PATCH', body }),
  pricingMonitor: (p) => A(`/pricing-monitor${qs(p)}`),
  partnerOfferings: (p) => A(`/partner-offerings${qs(p)}`),
  users: (p) => A(`/users${qs(p)}`),
  setEnabled: (id, enabled) => A(`/users/${id}/enabled`, { method: 'PATCH', body: { enabled } }),
  addStaff: (body) => A('/staff', { method: 'POST', body }),
  resetStaffPassword: (id) => A(`/users/${id}/reset-password`, { method: 'POST' }),
  districts: () => A('/locations/districts'),
  cities: (p) => A(`/locations/cities${qs(p)}`),
  cityActive: (id, enabled) => A(`/locations/cities/${id}/active`, { method: 'PATCH', body: { enabled } }),
  addCity: (body) => A('/locations/cities', { method: 'POST', body }),
  localities: (cityId) => A(`/locations/localities${qs({ cityId })}`),
  addLocality: (body) => A('/locations/localities', { method: 'POST', body }),
  localityActive: (id, enabled) => A(`/locations/localities/${id}/active`, { method: 'PATCH', body: { enabled } }),
  streets: (cityId) => A(`/locations/streets${qs({ cityId })}`),
  addStreet: (body) => A('/locations/streets', { method: 'POST', body }),
  streetActive: (id, enabled) => A(`/locations/streets/${id}/active`, { method: 'PATCH', body: { enabled } }),
  setRole: (id, role) => A(`/users/${id}/role`, { method: 'PATCH', body: { role } }),
  categories: () => A('/categories'),
  saveCategory: (id, body) => (id ? A(`/categories/${id}`, { method: 'PUT', body }) : A('/categories', { method: 'POST', body })),
  services: () => A('/services'),
  saveService: (id, body) => (id ? A(`/services/${id}`, { method: 'PUT', body }) : A('/services', { method: 'POST', body })),
  banners: () => A('/banners'),
  saveBanner: (id, body) => (id ? A(`/banners/${id}`, { method: 'PUT', body }) : A('/banners', { method: 'POST', body })),
  uploadBannerImage: (id, variant, file) => {
    const body = new FormData();
    body.append('file', file);
    return A(`/banners/${id}/images/${variant}`, { method: 'PUT', body });
  },
  removeBannerImage: (id, variant) => A(`/banners/${id}/images/${variant}`, { method: 'DELETE' }),
  deleteBanner: (id) => A(`/banners/${id}`, { method: 'DELETE' }),
  coupons: () => A('/coupons'),
  addCoupon: (body) => A('/coupons', { method: 'POST', body }),
  couponActive: (id, enabled) => A(`/coupons/${id}/active`, { method: 'PATCH', body: { enabled } }),
  broadcast: (body) => A('/notifications/broadcast', { method: 'POST', body }),
  broadcasts: () => A('/notifications/broadcasts'),
  audit: (p) => A(`/audit${qs(p)}`),
  logins: () => A('/security/logins'),
  sessions: () => A('/sessions'),
  revokeSession: (sid) => A(`/sessions/${sid}/revoke`, { method: 'POST' }),
  settings: () => A('/settings'),
  setFlag: (key, enabled) => A(`/flags/${key}`, { method: 'PATCH', body: { enabled } }),
  setSetting: (key, value) => A(`/settings/${key}`, { method: 'PATCH', body: { value } }),
  plans: () => A('/plans'),
  savePlan: (id, body) => A(`/plans/${id}`, { method: 'PUT', body }),
  emergencies: () => A('/emergencies'),
  emergencyStatus: (id, status) => A(`/emergencies/${id}/status`, { method: 'PATCH', body: { status } }),
  // admin notification bell uses the normal notification endpoints but with the admin token
  notifications: (page = 0) => api(`/notifications${qs({ page, size: 30 })}`, { admin: true }),
  unread: () => api('/notifications/unread-count', { admin: true }),
  readAll: () => api('/notifications/read-all', { method: 'POST', admin: true }),
  readOne: (id) => api(`/notifications/${id}/read`, { method: 'PATCH', admin: true }),
};
