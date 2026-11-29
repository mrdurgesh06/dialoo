import { cellKey, distanceMeters, LOW_ACCURACY_M, roundTo, SUGGEST_DISTANCE_M, validLatLng } from './geoMath.js';

/**
 * The ONE customer location system (framework-agnostic so it can be unit tested without a browser).
 * Three independent concepts are kept apart:
 *   current   = where the phone physically is (GPS). Never persisted. Never overwrites `selected` by itself.
 *   selected  = where the customer wants to discover / book services (header, nearby partners, serviceability).
 *   (the booking destination is NOT held here: it is confirmed per booking in the checkout and snapshotted by the server.)
 * Priority when the app opens: confirmed selection > default saved address > current GPS (only if permission already granted) > manual.
 *
 * deps: { api, position:{get(opts),permission()}, storage, session, now }
 */
export const LEGACY_KEYS = ['dialoo-loc', 'dialoo-recent-locs', 'dialoo-city', 'dialoo-city-manual'];   // old unscoped precise stores: purged
const DAY = 86400000, RECENT_MAX = 5, FRESH_GPS_MS = 30000, REVERSE_TTL = 600000, SERVICEABILITY_TTL = 120000;

const blank = () => ({
  userId: null, ready: false,
  current: { status: 'idle', permission: 'unknown', pos: null, accuracy: null, ts: null, source: null, error: null, lowAccuracy: false },
  selected: null, resolving: false,
  addresses: [], addressesLoaded: false, addressesError: false, defaultId: null,
  recents: [],
  serviceability: { status: 'unknown', cityId: null, cityName: null },
  suggestion: null,
});

export function makeSelection(p) {
  return {
    lat: Number(p.lat), lng: Number(p.lng), precision: p.precision === 'AREA' ? 'AREA' : 'PIN', source: p.source || 'MAP', label: p.label || null,
    savedAddressId: p.savedAddressId ?? null, placeId: p.placeId || null, cityId: p.cityId ?? null,
    locality: p.locality || '', city: p.city || '', district: p.district || '', state: p.state || '', pincode: p.pincode || '', formattedAddress: p.formattedAddress || '',
    confirmed: p.confirmed !== false, lowAccuracy: !!p.lowAccuracy,
  };
}

export function selectionFromAddress(a, { confirmed = true } = {}) {
  const label = a.label === 'OTHER' ? (a.custom_label || 'Other') : ({ HOME: 'Home', OFFICE: 'Office', FARM: 'Farm', SHOP: 'Shop' }[a.label] || a.label);
  return makeSelection({ lat: a.latitude, lng: a.longitude, precision: 'PIN', source: 'SAVED', label, savedAddressId: a.id, placeId: a.place_id,
    locality: a.locality, city: a.city, district: a.district, state: a.state, pincode: a.pincode, formattedAddress: a.address_line, confirmed });
}

export function createLocationStore({ api, position, storage, session, now = Date.now }) {
  let state = blank(); let uid = null; let started = false; let gen = 0; let authed = false;
  const subs = new Set();
  let inflightPos = null; const revInflight = new Map(); const revCache = new Map(); const svcCache = new Map(); let svcSeq = 0; let saving = null;

  const notify = () => subs.forEach((f) => { try { f(); } catch { /* a bad subscriber must not break the others */ } });
  const set = (patch) => { state = { ...state, ...patch }; notify(); };
  const setCurrent = (patch) => set({ current: { ...state.current, ...patch } });

  // ---- storage: only area-level, non-contact data, scoped to the signed-in account (or 'guest') ----
  const key = (k, u = uid) => `dialoo-${k}:${u}`;
  const rd = (k) => { try { const v = storage.getItem(k); return v ? JSON.parse(v) : null; } catch { return null; } };
  const wr = (k, v) => { try { storage.setItem(k, JSON.stringify(v)); } catch { /* quota / private mode: location still works in memory */ } };
  const rm = (k) => { try { storage.removeItem(k); } catch { /* ignore */ } };
  const areaOnly = (s) => ({ lat: roundTo(s.lat, 3), lng: roundTo(s.lng, 3), precision: 'AREA', source: s.source, label: s.label, savedAddressId: s.savedAddressId, cityId: s.cityId,
    locality: s.locality, city: s.city, district: s.district, state: s.state, pincode: s.pincode, confirmed: s.confirmed, t: now() });
  const clearKeys = (u) => ['svcloc', 'recents', 'sugg'].forEach((k) => rm(key(k, u)));

  // ---- lifecycle ----
  function start({ userId, authed: isAuthed }) {
    const next = String(userId == null ? 'guest' : userId);
    if (started && uid === next) return Promise.resolve();
    if (started) clearKeys(uid);                      // account switch: the previous account's local traces are removed
    LEGACY_KEYS.forEach(rm);
    uid = next; started = true; authed = !!isAuthed; gen += 1; inflightPos = null; revInflight.clear(); svcCache.clear(); saving = null;
    state = { ...blank(), userId: uid, recents: (rd(key('recents')) || []).slice(0, RECENT_MAX) };
    notify();
    return init(gen);
  }
  /** Logout / unmount: forget everything about this account on this device. */
  function clearAccount() { if (started) clearKeys(uid); started = false; uid = null; gen += 1; state = blank(); notify(); }

  async function init(my) {
    const cached = rd(key('svcloc'));
    if (cached && validLatLng(cached.lat, cached.lng)) set({ selected: makeSelection({ ...cached, confirmed: cached.confirmed !== false }) });   // instant paint
    const [srv, rows, perm] = await Promise.allSettled([authed ? api.serviceLocation() : null, authed ? api.addresses() : [], position.permission()]);
    if (my !== gen) return;
    const addresses = rows.status === 'fulfilled' && Array.isArray(rows.value) ? rows.value : [];
    set({ addresses, addressesLoaded: rows.status === 'fulfilled', addressesError: authed && rows.status === 'rejected', defaultId: addresses.find((a) => a.is_default)?.id ?? null, current: { ...state.current, permission: perm.status === 'fulfilled' ? perm.value : 'unknown' } });

    let sel = null; const s = srv.status === 'fulfilled' ? srv.value : null;
    if (s && s.latitude != null && validLatLng(Number(s.latitude), Number(s.longitude))) sel = fromServer(s, addresses, cached);   // 1. previously confirmed (server)
    else if (cached && cached.confirmed !== false && validLatLng(cached.lat, cached.lng)) sel = makeSelection(cached);          // 1b. confirmed on this device (guest / offline)
    if (!sel) { const d = addresses.find((a) => a.is_default && a.latitude != null); if (d) sel = selectionFromAddress(d, { confirmed: false }); }   // 2. default saved address (derived, not stored)
    if (sel) { set({ selected: sel, ready: true }); fillText(sel); checkServiceability(sel); }
    else if (state.selected && !state.selected.confirmed) { set({ selected: null }); }
    if (my !== gen) return;

    if (!sel) {
      set({ ready: true });
      if (state.current.permission === 'granted') await locateAsSelection({ confirmed: false, auto: true });                       // 3. GPS, only when already allowed
    } else if (state.current.permission === 'granted') { await maybeSuggest(my); }   // `ready` is already true above, so this never delays the UI
    if (my === gen) set({ ready: true });
  }

  function fromServer(s, addresses, cached) {
    const saved = s.savedAddressId != null ? addresses.find((a) => a.id === s.savedAddressId) : null;
    if (saved && saved.latitude != null) return selectionFromAddress(saved, { confirmed: true });
    const p = { lat: Number(s.latitude), lng: Number(s.longitude) };
    const near = cached && distanceMeters(p, cached) < 500 ? cached : {};
    return makeSelection({ ...near, ...p, precision: s.precision, source: s.source, label: s.label, placeId: s.placeId, cityId: s.cityId, confirmed: true });
  }

  // ---- current device location (single flight, short freshness window, never continuous) ----
  async function permission() { try { const p = await position.permission(); setCurrent({ permission: p }); return p; } catch { return state.current.permission; } }

  function detectCurrent({ force = false } = {}) {
    if (inflightPos) return inflightPos;
    const c = state.current;
    if (!force && c.status === 'ok' && c.ts && now() - c.ts < FRESH_GPS_MS) return Promise.resolve(c);
    setCurrent({ status: 'loading', error: null });
    const my = gen;
    inflightPos = (async () => {
      try {
        const p = await position.get({ timeout: 12000 });
        if (my !== gen) return state.current;
        setCurrent({ status: 'ok', permission: 'granted', pos: { lat: p.lat, lng: p.lng }, accuracy: p.accuracy ?? null, ts: now(), source: 'GPS', error: null, lowAccuracy: (p.accuracy ?? 0) > LOW_ACCURACY_M });
      } catch (e) {
        if (my !== gen) return state.current;
        const code = e.code === 'DENIED' ? 'DENIED' : e.code === 'UNSUPPORTED' ? 'UNSUPPORTED' : e.reason === 'TIMEOUT' ? 'TIMEOUT' : e.reason === 'UNAVAILABLE' ? 'GPS_OFF' : 'FAILED';
        setCurrent({ status: 'error', error: code, permission: code === 'DENIED' ? 'denied' : code === 'UNSUPPORTED' ? 'unavailable' : state.current.permission });
      } finally { inflightPos = null; }
      return state.current;
    })();
    return inflightPos;
  }

  // ---- reverse geocoding (de-duplicated + cached; the server also caches and caps) ----
  async function reverse(pos) {
    const k = cellKey(pos, 4); const hit = revCache.get(k);
    if (hit && now() - hit.t < REVERSE_TTL) return hit.v;
    if (revInflight.has(k)) return revInflight.get(k);
    const p = api.reverse(pos.lat, pos.lng).then((r) => {
      const v = { formattedAddress: r.address || '', locality: r.locality || '', city: r.city || r.cityName || '', district: r.district || '', state: r.state || '', pincode: r.pincode || '',
        placeId: r.placeId || null, cityId: r.serviceable ? r.cityId : null, serviceable: r.serviceable !== false, cityName: r.cityName || null, rawCityId: r.cityId ?? null };
      revCache.set(k, { t: now(), v }); return v;
    }).finally(() => revInflight.delete(k));
    revInflight.set(k, p); return p;
  }
  const reverseSafe = async (pos) => { try { return await reverse(pos); } catch { return null; } };

  async function fillText(sel) {   // restored coordinates without readable text: look it up once, never move the pin
    if (sel.locality || sel.city || sel.savedAddressId || sel.source === 'CITY') return;
    const p = await reverseSafe(sel);
    const cur = state.selected;
    if (!p || !cur || cur.lat !== sel.lat || cur.lng !== sel.lng) return;
    set({ selected: { ...cur, locality: p.locality, city: p.city, district: p.district, state: p.state, pincode: p.pincode, formattedAddress: p.formattedAddress, cityId: cur.cityId ?? p.cityId } });
  }

  // ---- selecting a service location ----
  function select(loc, { persist = true } = {}) {
    const sel = makeSelection(loc);
    if (!validLatLng(sel.lat, sel.lng)) return null;
    set({ selected: sel, suggestion: null });
    if (sel.confirmed && persist) {
      wr(key('svcloc'), areaOnly(sel));
      if (authed) api.saveServiceLocation({ latitude: sel.lat, longitude: sel.lng, precision: sel.precision, source: sel.source, savedAddressId: sel.savedAddressId, cityId: sel.cityId, placeId: sel.placeId,
        label: sel.source === 'SAVED' ? sel.label : null }).catch(() => {});
      if (sel.source !== 'SAVED') pushRecent(sel);
    }
    if (loc.serviceable !== undefined && !loc.needsCheck) set({ serviceability: { status: loc.serviceable ? 'SERVICEABLE' : 'OUTSIDE_COVERAGE', cityId: loc.rawCityId ?? sel.cityId, cityName: loc.cityName || null } });
    else checkServiceability(sel);
    return sel;
  }

  function selectAddress(a) {
    if (a.latitude == null || a.longitude == null) return { needsConfirm: true };
    return { ok: true, selection: select(selectionFromAddress(a, { confirmed: true })) };
  }
  const selectCity = (c) => select({ lat: Number(c.latitude), lng: Number(c.longitude), precision: 'AREA', source: 'CITY', city: c.name, district: c.district, state: c.state, cityId: c.id, serviceable: true, cityName: c.name });

  async function locateAsSelection({ confirmed = true, auto = false } = {}) {
    const cur = await detectCurrent({ force: !auto });
    if (cur.status !== 'ok') return { ok: false, error: cur.error };
    set({ resolving: true });
    const place = await reverseSafe(cur.pos);
    set({ resolving: false });
    if (state.selected && state.selected.confirmed && auto) return { ok: true, kept: true };    // a confirmed choice is never silently replaced
    const sel = select({ lat: cur.pos.lat, lng: cur.pos.lng, precision: 'PIN', source: 'GPS', ...(place || {}), confirmed, lowAccuracy: cur.lowAccuracy, needsCheck: !place }, { persist: confirmed });
    return { ok: true, selection: sel };
  }

  function pushRecent(sel) {
    const item = { lat: roundTo(sel.lat, 3), lng: roundTo(sel.lng, 3), locality: sel.locality, city: sel.city, state: sel.state, pincode: sel.pincode, label: sel.source === 'CITY' ? null : sel.label, source: sel.source, cityId: sel.cityId, t: now() };
    const list = [item, ...state.recents.filter((r) => cellKey(r, 3) !== cellKey(item, 3))].slice(0, RECENT_MAX);
    set({ recents: list }); wr(key('recents'), list);
  }
  function clearRecents() { set({ recents: [] }); rm(key('recents')); }

  // ---- "you are in a different place" suggestion (once per session, remembered for a day, never repeated) ----
  async function maybeSuggest(my) {
    if (session.getItem('dialoo-sugg-shown')) return;
    const cur = await detectCurrent({});
    if (my !== gen || cur.status !== 'ok') return;
    const sel = state.selected; if (!sel || !sel.confirmed) return;
    const d = distanceMeters(sel, cur.pos); if (d < SUGGEST_DISTANCE_M) return;
    const k = cellKey(cur.pos, 2); const gone = rd(key('sugg'));
    if (gone && gone.k === k && now() - gone.t < DAY) return;
    try { session.setItem('dialoo-sugg-shown', '1'); } catch { /* ignore */ }
    set({ suggestion: { pos: cur.pos, distanceM: Math.round(d) } });
  }
  function dismissSuggestion() { const s = state.suggestion; if (s) wr(key('sugg'), { k: cellKey(s.pos, 2), t: now() }); set({ suggestion: null }); }
  const acceptSuggestion = async () => { set({ suggestion: null }); return locateAsSelection({ confirmed: true }); };

  // ---- serviceability (area level for the header; booking calls verify() for the exact spot) ----
  async function checkServiceability(sel, { categorySlug = null } = {}) {
    const k = `${cellKey(sel, 3)}|${categorySlug || ''}`; const hit = svcCache.get(k);
    if (hit && now() - hit.t < SERVICEABILITY_TTL) { applyService(sel, hit.v); return hit.v; }
    const my = ++svcSeq;
    set({ serviceability: { ...state.serviceability, status: 'checking' } });
    try {
      const r = await api.serviceability(sel.lat, sel.lng, categorySlug);
      if (my !== svcSeq) return null;                        // a newer selection already asked: this answer is stale
      svcCache.set(k, { t: now(), v: r }); applyService(sel, r); return r;
    } catch (e) {
      if (my !== svcSeq) return null;
      set({ serviceability: { status: e.network ? 'OFFLINE' : 'TEMPORARILY_UNAVAILABLE', cityId: null, cityName: null } }); return null;
    }
  }
  function applyService(sel, r) {
    const cur = state.selected;
    const patch = { serviceability: { status: r.status, cityId: r.cityId ?? null, cityName: r.cityName ?? null } };
    if (cur && cur.lat === sel.lat && cur.lng === sel.lng && !cur.cityId && r.cityId && r.status !== 'OUTSIDE_COVERAGE') patch.selected = { ...cur, cityId: r.cityId };
    set(patch);
  }
  /** One-off exact check used right before a booking is created. Does not touch header state. */
  async function verify(pos, categorySlug = null) {
    try { return await api.serviceability(pos.lat, pos.lng, categorySlug); } catch (e) { return { status: e.network ? 'OFFLINE' : 'TEMPORARILY_UNAVAILABLE' }; }
  }

  // ---- address book ----
  async function refreshAddresses() {
    if (!authed) return [];
    const my = gen; const rows = await api.addresses();
    if (my !== gen) return [];
    const patch = { addresses: rows, addressesLoaded: true, addressesError: false, defaultId: rows.find((a) => a.is_default)?.id ?? null };
    const sel = state.selected;
    if (sel && sel.savedAddressId != null) {
      const row = rows.find((a) => a.id === sel.savedAddressId);
      if (!row) patch.selected = { ...sel, savedAddressId: null };                                            // deleted elsewhere: the chosen place stays, the link goes
      else if (row.latitude != null) patch.selected = { ...selectionFromAddress(row), cityId: sel.cityId };   // edited: header follows the new details
    }
    set(patch); return rows;
  }
  function saveAddress(payload, { id = null, makeSelected = false } = {}) {
    if (saving) return saving;                                  // double tap / retry shares the request in flight
    saving = (async () => {
      try {
        const r = id ? await api.updateAddress(id, payload) : await api.addAddress(payload);
        const newId = id ?? r.id;
        const rows = await refreshAddresses();
        const row = rows.find((a) => a.id === newId);
        if (row && (makeSelected || (id && state.selected?.savedAddressId === id))) selectAddress(row);
        return { id: newId, duplicate: !!r.duplicate, row };
      } finally { saving = null; }
    })();
    return saving;
  }
  async function removeAddress(id) {
    await api.deleteAddress(id);
    const sel = state.selected;
    if (sel && sel.savedAddressId === id) set({ selected: { ...sel, savedAddressId: null, label: null, source: 'MAP' } });
    await refreshAddresses();
  }
  /** Retry button: never throws, reports through state. */
  async function reloadAddresses() { try { await refreshAddresses(); return true; } catch { set({ addressesError: true, addressesLoaded: true }); return false; } }
  async function makeDefault(id) { await api.setDefault(id); await refreshAddresses(); }

  return {
    getState: () => state, subscribe: (f) => { subs.add(f); return () => subs.delete(f); },
    start, clearAccount, permission, detectCurrent, reverse: reverseSafe, select, selectAddress, selectCity, locateAsSelection, clearRecents,
    dismissSuggestion, acceptSuggestion, checkServiceability, verify, refreshAddresses, reloadAddresses, saveAddress, removeAddress, makeDefault,
  };
}
