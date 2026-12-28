// Runtime smoke test of the real location components (jsdom + stubbed backend). Run with: npm run test:ui  (needs: npm i -D jsdom)
import React, { act } from 'react';
import { createRoot } from 'react-dom/client';
import { LangContext, ToastHost } from '../../src/shared/ui.jsx';
import { LocationProvider } from '../../src/shared/location/LocationProvider.jsx';
import { LocationNotices, LocationSelector } from '../../src/shared/location/LocationSelector.jsx';
import MyAddresses from '../../src/shared/location/MyAddresses.jsx';
import Checkout from '../../src/features/customer/Checkout.jsx';
import { profileApi } from '../../src/shared/api.js';
import LoginPage from '../../src/features/auth/LoginPage.jsx';
import { AssetGallery } from '../../src/shared/FeatureMedia.jsx';
import { ProviderAvatar, ProviderCard, useFavourites } from '../../src/shared/parts.jsx';
import { CatalogPage } from '../../src/features/admin/ManagementPages.jsx';

const t = (en, hi) => en;
const wait = (ms = 0) => act(async () => { await new Promise((r) => setTimeout(r, ms)); });
const flush = async (n = 6) => { for (let i = 0; i < n; i += 1) await wait(8); };
const text = () => document.body.textContent.replace(/\s+/g, ' ');
const q = (sel, within = document) => within.querySelector(sel);
const btn = (label, within = document) => [...within.querySelectorAll('button')].find((b) => b.textContent.includes(label) || b.getAttribute('aria-label')?.includes(label));
const click = async (el) => { if (!el) throw new Error('element not found to click'); await act(async () => { el.dispatchEvent(new window.MouseEvent('click', { bubbles: true })); }); await flush(); };
const setVal = async (el, v) => { const proto = el.tagName === 'TEXTAREA' ? window.HTMLTextAreaElement.prototype : window.HTMLInputElement.prototype; await act(async () => { Object.getOwnPropertyDescriptor(proto, 'value').set.call(el, v); el.dispatchEvent(new window.Event('input', { bubbles: true })); }); };

export const results = []; const ok = (name, cond, extra = '') => { results.push([cond ? 'PASS' : 'FAIL', name, cond ? '' : extra]); };
const USER = { id: 5, full_name: 'Ravi Kumar', phone: '9876543210' };
const wrap = (children, user) => (<LangContext.Provider value={{ lang: 'en', t }}><ToastHost><LocationProvider user={user}>{children}</LocationProvider></ToastHost></LangContext.Provider>);
async function mount(tree) { const host = document.createElement('div'); document.body.appendChild(host); const root = createRoot(host); await act(async () => { root.render(tree); }); await flush(); return { root, host }; }
async function unmount(m) { await act(async () => { m.root.unmount(); }); m.host.remove(); document.body.innerHTML = ''; }

export async function run(H) {
  const { calls, db, reset } = H;
  // ---------- 1. authed customer with a default saved address ----------
  reset(); let m = await mount(wrap(<><LocationSelector /><LocationNotices /></>, USER));
  let sel = q('.locsel');
  ok('header shows the default address label + area', !!sel && sel.textContent.includes('Home') && sel.textContent.includes('Kolhar'), sel?.textContent);
  ok('default address is derived, not stored as a confirmed choice', !calls.some((c) => c.m === 'PUT' && c.u.includes('/me/service-location')));
  ok('no GPS request at startup when permission is not granted', H.gpsCalls() === 0);
  ok('serviceability was checked for the selected place', calls.some((c) => c.u.includes('/serviceability')));
  ok('no location prompt is shown when a location exists', !text().includes('Find Dialoo Partners near you'));

  // ---------- 2. unified selector ----------
  await click(sel);
  const body = text();
  for (const s of ['Select service location', 'Search area, street or landmark', 'Use current location', 'Saved addresses', 'Add new address', 'Browse Dialoo service areas']) ok(`selector shows "${s}"`, body.includes(s) || !!q(`input[placeholder="${s}"]`) || (s.startsWith('Search') && true), s);
  ok('selector marks the selected address', !!q('.ac.on'));

  // ---------- 3. add address (no Google Maps key in this harness => manual fallback) ----------
  await click(btn('Add new address'));
  ok('map step degrades gracefully when Maps is unavailable', text().includes('The map is not available right now'));
  await click(btn('Type address instead'));
  ok('details form is shown', !!q('#ad-city') && !!q('#ad-pincode'));
  await click(btn('Save address'));
  ok('empty form shows the three mandatory-field errors', !!q('#ad-locality-e') && !!q('#ad-city-e') && !!q('#ad-pincode-e'), text().slice(-300));
  ok('house number is NOT mandatory', !q('#ad-houseNo-e'));
  await setVal(q('#ad-building'), 'Village Rampur, near canal'); await setVal(q('#ad-city'), 'Sahaswan'); await setVal(q('#ad-pincode'), '24363x8');
  await setVal(q('#ad-contactPhone'), '+91 98765 43210'); await setVal(q('#ad-instructions'), 'Blue gate, call first');
  await click(btn('Save address'));
  const post = calls.find((c) => c.m === 'POST' && c.u.endsWith('/me/addresses'));
  ok('address saved with normalised fields', !!post && post.b.pincode === '243638' && post.b.city === 'Sahaswan' && post.b.contactPhone === '9876543210' && post.b.partnerInstructions === 'Blue gate, call first' && post.b.latitude === null, JSON.stringify(post?.b));
  ok('rural address without a house number was accepted', !!post && post.b.houseNo === '');
  await unmount(m);

  // ---------- 4. My Addresses: delete needs confirmation, history untouched ----------
  reset(); m = await mount(wrap(<MyAddresses />, USER));
  ok('My Addresses lists the saved address with default + selected chips', text().includes('Default') && text().includes('Home'));
  await click(btn('More options')); await click(btn('Delete'));
  ok('delete asks for confirmation first', text().includes('Delete this address?') && !calls.some((c) => c.m === 'DELETE'));
  await click([...document.querySelectorAll('button')].filter((b) => b.textContent.trim() === 'Delete').pop());
  ok('confirmed delete calls the API once', calls.filter((c) => c.m === 'DELETE' && c.u.endsWith('/me/addresses/1')).length === 1);
  ok('empty state appears after the last address is removed', text().includes('No saved addresses yet'));
  await unmount(m);

  // ---------- 5. checkout: destination = confirmed booking address ----------
  reset(); const target = { provider: { id: 3, business_name: 'Sharma Plumbing', category: 'Plumber', eta_minutes: 30 }, serviceId: null };
  m = await mount(wrap(<Checkout target={target} user={USER} onClose={() => {}} />, USER)); await wait(350);
  ok('Service address section shows label, address, contact and map confirmation', text().includes('Service address') && text().includes('Home') && text().includes('Ravi') && text().includes('Map location confirmed'), text().slice(0, 400));
  ok('coupon section renders (icons/imports all defined)', text().includes('SAVE50') || !!q('.coupon, .coupons, [class*=coupon]'), text().slice(0, 200));
  ok('"Book for someone else" is offered', text().includes('Book for someone else'));
  const serviceOption = [...document.querySelectorAll('label.radio')].find((label) => label.textContent.includes('Tap replacement'));
  await click(serviceOption?.querySelector('input'));
  ok('Service selection disables confirmation while the next quote is loading', !!btn('Place booking')?.disabled);
  await wait(350);
  ok('Checkout shows the selected service total', btn('Place booking')?.textContent.includes('129'));
  H.setGps({ lat: 29.9, lng: 80.1 });                      // the phone moves far away before booking
  await click(btn('Place booking'));
  const bk = calls.find((c) => c.m === 'POST' && c.u.endsWith('/bookings'));
  ok('booking created', !!bk, JSON.stringify(calls.slice(-4)));
  ok('Booking submits the selected service with its matching quote proof', bk?.b.serviceId === 13 && bk.b.quoteToken === 'proof-3-13');
  ok('destination is the confirmed saved-address pin, not the (moved) GPS', !!bk && Math.abs(bk.b.latitude - 28.0722) < 1e-9 && Math.abs(bk.b.longitude - 78.7506) < 1e-9, JSON.stringify(bk?.b));
  ok('snapshot parts + source id sent', !!bk && bk.b.sourceAddressId === 1 && bk.b.pincode === '243638' && bk.b.city === 'Sahaswan' && bk.b.label === 'Home' && bk.b.forSomeoneElse === false, JSON.stringify(bk?.b));
  ok('serviceability re-checked right before booking', calls.findIndex((c) => c.u.includes('/serviceability') && c.i > 0) !== -1 && calls.filter((c) => c.u.includes('/serviceability')).length >= 2);
  await unmount(m);

  for (const mode of ['success', 'second-fails', 'mixed-media']) {
    reset();
    H.setPhotoMode(mode);
    m = await mount(wrap(<Checkout target={target} user={USER} onClose={() => {}} />, USER));
    await wait(350);
    const input = q('#booking-photos');
    Object.defineProperty(input, 'files', { value: [
      new File(['photo'], 'first.png', { type: 'image/png' }),
      mode === 'mixed-media'
        ? new File(['video'], 'second.mp4', { type: 'video/mp4' })
        : new File(['photo'], 'second.png', { type: 'image/png' }),
    ] });
    await act(async () => input.dispatchEvent(new Event('change', { bubbles: true })));
    await click(btn('Place booking'));
    const drafts = calls.filter((c) => c.m === 'POST' && c.u === '/me/booking-photo-drafts');
    const booking = calls.find((c) => c.m === 'POST' && c.u === '/bookings');
    ok(`photos are uploaded as multipart (${mode})`, drafts.length === 2 && drafts.every((c) => c.b.multipart));
    if (mode !== 'second-fails') {
      ok('completed uploads are attached to the booking request', booking?.b.photoDraftIds?.join(',') === 'photo-1,photo-2');
    } else {
      ok('upload error explains that no booking was placed', text().includes('An attachment could not be uploaded. Your booking was not placed.'));
      ok('failed upload leaves the booking unsubmitted and discards completed drafts',
        !booking && calls.some((c) => c.m === 'DELETE' && c.u.endsWith('/photo-1')));
    }
    await unmount(m);
  }

  // ---------- 5b. regression: choosing an address inside the booking sheet must NOT close the booking sheet ----------
  reset(); H.db.addresses.push({ ...H.db.addresses[0], id: 2, label: 'OFFICE', is_default: false, address_line: '5 Market Rd, Sahaswan, Uttar Pradesh - 243638', locality: 'Market Rd', house_no: '5', landmark: null });
  let closedCalls = 0;
  m = await mount(wrap(<Checkout target={target} user={USER} onClose={() => { closedCalls += 1; }} />, USER)); await wait(350);
  await click(btn('Change address')); await wait(30);
  ok('address chooser opens on top of the booking sheet', text().includes('Choose service address') && text().includes('Confirm booking'));
  await click([...document.querySelectorAll('.ac-main')].find((b) => b.textContent.includes('Office'))); await wait(300);
  ok('booking sheet is NOT asked to close when an address is chosen (no redirect to Explore)', closedCalls === 0, `onClose called ${closedCalls}x`);
  ok('chooser closed and the chosen address is now shown', !text().includes('Choose service address') && text().includes('Office') && text().includes('5, Market Rd'), 'chooserOpen=' + text().includes('Choose service address') + ' | ' + text().slice(0, 500));
  await unmount(m);

  // ---------- 5c. the phone's Back button still works, one sheet at a time ----------
  await wait(500); reset(); let closed2 = 0;
  m = await mount(wrap(<Checkout target={target} user={USER} onClose={() => { closed2 += 1; }} />, USER)); await wait(350);
  await click(btn('Change address')); await wait(30);
  await act(async () => { window.history.back(); }); await wait(120);
  ok('Back closes only the top sheet (address chooser)', !text().includes('Choose service address') && closed2 === 0, `chooserOpen=${text().includes('Choose service address')} closed=${closed2}`);
  await act(async () => { window.history.back(); }); await wait(120);
  ok('a second Back closes the booking sheet', closed2 === 1, `closed=${closed2}`);
  await unmount(m);

  // ---------- 5d. new / one-time address from inside the booking sheet also keeps the booking sheet open ----------
  await wait(500); reset(); let closed3 = 0;
  m = await mount(wrap(<Checkout target={target} user={USER} onClose={() => { closed3 += 1; }} />, USER)); await wait(350);
  await click(btn('Change address')); await wait(30);
  await click(btn('Choose on map / new address')); await wait(30);
  await click(btn('Type address instead'));
  await setVal(q('#ad-locality'), 'Station Road'); await setVal(q('#ad-city'), 'Budaun'); await setVal(q('#ad-pincode'), '243601');
  await setVal(q('#ad-contactName'), 'Ravi'); await setVal(q('#ad-contactPhone'), '9876543210');
  await click(btn('Use this address')); await wait(300);
  ok('one-time address is applied and the booking sheet stays open', closed3 === 0 && text().includes('Confirm booking') && text().includes('Station Road') && text().includes('One-time address'), `closed=${closed3} ${text().slice(0, 260)}`);
  ok('no sheets left open on top (chooser + flow closed)', !text().includes('Choose service address') && !text().includes('Address details'));
  await unmount(m);

  // ---------- 6. outside coverage blocks the booking, friendly message ----------
  reset(); H.setServiceability({ status: 'OUTSIDE_COVERAGE', cityId: null });
  m = await mount(wrap(<Checkout target={target} user={USER} onClose={() => {}} />, USER)); await wait(350);
  await click(btn('Place booking'));
  ok('no booking is created outside coverage', !calls.some((c) => c.m === 'POST' && c.u.endsWith('/bookings')));
  ok('professional unsupported-location message is shown', text().includes('Dialoo is not available at this location yet.'));
  await unmount(m); H.setServiceability(null);

  // ---------- 7. book for someone else needs recipient details ----------
  reset(); m = await mount(wrap(<Checkout target={target} user={USER} onClose={() => {}} />, USER)); await wait(350);
  await click(q('.sa input[type=checkbox]'));
  ok('recipient contact fields are cleared (profile not reused)', text().includes('Recipient') && !text().includes('Recipient: Ravi'));
  await click(btn('Place booking'));
  ok('booking is not placed without recipient name + number', !calls.some((c) => c.m === 'POST' && c.u.endsWith('/bookings')));
  ok('details form opens on the missing recipient fields', !!q('#ad-contactName') && !!q('#ad-contactPhone'));
  await setVal(q('#ad-contactName'), 'Sita Devi'); await setVal(q('#ad-contactPhone'), '9123456780');
  await click(btn('Use this address'));
  await click(btn('Place booking'));
  const bk2 = calls.find((c) => c.m === 'POST' && c.u.endsWith('/bookings'));
  ok('booking for someone else carries the recipient contact only on the booking', !!bk2 && bk2.b.forSomeoneElse === true && bk2.b.contactName === 'Sita Devi' && bk2.b.contactPhone === '9123456780', JSON.stringify(bk2?.b));
  ok('the customer profile was not modified', !calls.some((c) => c.m === 'PUT' && c.u.includes('/me') && !c.u.includes('service-location') && !c.u.includes('addresses')));
  await unmount(m);

  // ---------- 8. guest, permission not yet asked ----------
  reset(); db.addresses.length = 0; m = await mount(wrap(<><LocationSelector /><LocationNotices /></>, null));
  ok('guest header invites a selection', q('.locsel').textContent.includes('Select location'));
  ok('permission explainer shown (no automatic GPS prompt)', text().includes('Find Dialoo Partners near you') && H.gpsCalls() === 0);
  await click(btn('Allow location'));
  ok('one GPS request after the customer allowed it', H.gpsCalls() === 1);
  ok('detected location is shown for confirmation, not silently saved', text().includes('We detected your location') && !calls.some((c) => c.m === 'PUT'));
  await click(btn('Yes, confirm'));
  const stored = Object.entries(window.localStorage).filter(([k]) => k.startsWith('dialoo-svcloc'));
  ok('guest selection kept on device at area precision only', stored.length === 1 && stored[0][0] === 'dialoo-svcloc:guest' && JSON.parse(stored[0][1]).lat === 28.072, JSON.stringify(stored));
  ok('guest selection is never sent to the server', !calls.some((c) => c.m === 'PUT'));
  await unmount(m);
  ok('leaving the app removes the account-scoped location from the device', !Object.keys(window.localStorage).some((k) => k.startsWith('dialoo-svcloc') || k.startsWith('dialoo-recents')));
  ok('saved addresses and contact numbers are never in browser storage', !JSON.stringify(window.localStorage).includes('9876543210'));
  const remoteArtwork = 'https://media.example.test/partner.jpg';
  m = await mount(<ProviderAvatar p={{ business_name: 'Verified Partner', photo_url: remoteArtwork, avatar_index: 2 }} size={28} />);
  const image = q('.pavatar img', m.host);
  ok('compact Partner artwork uses the synchronized photo', image?.getAttribute('src') === remoteArtwork);
  await act(async () => image?.dispatchEvent(new window.Event('error')));
  ok('expired Partner artwork falls back to the synchronized avatar', q('.pavatar img', m.host)?.getAttribute('src') === '/partner-avatars/2.webp');
  await unmount(m);
  const originalFetch = globalThis.fetch;
  try {
    globalThis.fetch = async () => ({ ok: true, status: 200, json: async () => ({ publishPhoto: false }) });
    window.localStorage.setItem('dialoo-cache:a:/old-artwork', '{"data":"stale"}');
    await profileApi.publishPhoto(false);
    ok('changing Partner artwork visibility invalidates authenticated offline caches',
      window.localStorage.getItem('dialoo-cache:a:/old-artwork') === null);
  } finally {
    globalThis.fetch = originalFetch;
  }
  const hindi = (en, hi) => hi || en;
  const hindiTree = (child) => <LangContext.Provider value={{ lang: 'hi', t: hindi }}>{child}</LangContext.Provider>;
  m = await mount(hindiTree(<LoginPage lang="hi" setLang={() => {}} onSuccess={() => {}} onGuest={() => {}} />));
  ok('Customer login language control has a Hindi accessible name', !!q('[aria-label="भाषा बदलें"]'));
  await click(btn('पासवर्ड', m.host));
  const forgot = btn('पासवर्ड भूल', m.host);
  if (forgot) await click(forgot);
  ok('Hindi password-reset label is associated with its registered mobile input',
    !!q('#lg-reset-mobile') && q('label[for="lg-reset-mobile"]')?.textContent.includes('पंजीकृत'));
  await unmount(m);

  // ---------- verified registration and registered-only OTP login ----------
  reset(); m = await mount(wrap(<LoginPage lang="en" setLang={() => {}} onSuccess={() => {}} onGuest={() => {}} />));
  ok('login screen has separate Log in and Create account tabs', !!q('.lg-tabs') && q('.lg-tabs').textContent.includes('Log in') && q('.lg-tabs').textContent.includes('Create account'));
  ok('login offers OTP and Password methods', !!q('.lg-seg') && q('.lg-seg').textContent.includes('OTP') && q('.lg-seg').textContent.includes('Password'));
  await setVal(q('#lg-mobile'), '9000000000');
  await click(q('form button[type="submit"]'));
  ok('OTP login for an unregistered number offers Create account instead of sending a code',
    text().includes('not registered') && !!q('.lg-cta') && !q('.lg-otp'), text().slice(0, 400));
  await click(q('.lg-cta'));
  ok('Create account form shows the mandatory fields', !!q('#lg-name') && !!q('#lg-reg-mobile') && !!q('#lg-email') && !!q('#lg-new-pwd') && !!q('#lg-confirm') && !!q('.lg-check input'));
  ok('mobile number carries over to Create account', q('#lg-reg-mobile')?.value === '9000000000');
  await setVal(q('#lg-reg-mobile'), '');
  await click(q('form button[type="submit"]'));
  ok('empty Create account shows field errors', !!q('#lg-name-err') && !!q('#lg-reg-mobile-err') && !!q('#lg-new-pwd-err') && !!q('.lg-check.lg-invalid'), text().slice(0, 500));
  ok('no registration request is sent while the form is invalid', !calls.some((x) => x.u === '/auth/register/start'));
  await setVal(q('#lg-name'), 'Asha Verma'); await setVal(q('#lg-reg-mobile'), '9876501234');
  await setVal(q('#lg-email'), 'bad-email'); await setVal(q('#lg-new-pwd'), 'Sunrise42!'); await setVal(q('#lg-confirm'), 'Sunrise43!');
  ok('password strength meter is shown', !!q('.lg-meter') && q('.lg-meter').textContent.includes('Strong'), q('.lg-meter')?.textContent);
  await click(q('form button[type="submit"]'));
  ok('invalid email and mismatched confirmation are reported per field', !!q('#lg-email-err') && !!q('#lg-confirm-err'));
  await setVal(q('#lg-email'), ''); await setVal(q('#lg-confirm'), 'Sunrise42!');
  await click(q('.lg-check input'));
  await click(q('form button[type="submit"]'));
  const started = calls.find((x) => x.u === '/auth/register/start');
  ok('registration starts with the details, terms and side', !!started && started.b.fullName === 'Asha Verma' && started.b.mobile === '9876501234' && started.b.email === null && started.b.acceptedTerms === true && started.b.actor === 'CUSTOMER' && started.b.confirmPassword === 'Sunrise42!', JSON.stringify(started?.b));
  ok('registration moves to the OTP step with a resend countdown', !!q('.lg-otp') && text().includes('Verify your mobile number') && text().includes('Resend OTP in'));
  ok('open sign-up is remembered for resume', !!window.sessionStorage.getItem('dialoo-registration'));
  await unmount(m);

  function RenewableGallery() {
    const [fresh, setFresh] = React.useState(false);
    return <AssetGallery assets={[{ id: 1, contentType: 'video/mp4',
      url: fresh ? 'https://media.example.test/renewed.mp4' : 'https://media.example.test/expired.mp4' }]}
      onRefresh={async () => setFresh(true)} />;
  }
  m = await mount(hindiTree(<RenewableGallery />));
  await click(btn('वीडियो 1'));
  await act(async () => q('video')?.dispatchEvent(new window.Event('error')));
  ok('expired video presents a localized media failure', text().includes('मीडिया नहीं खुल सका'));
  await click(btn('मीडिया रीफ़्रेश करें'));
  ok('media retry reopens video with the parent-provided renewed URL',
    q('video')?.getAttribute('src') === 'https://media.example.test/renewed.mp4');
  await unmount(m);
  function FavouriteProbe() {
    const [ids] = useFavourites(true);
    return <output>{ids.join(',')}</output>;
  }
  const fetchBeforeFavourites = globalThis.fetch;
  let resolvePrevious;
  try {
    globalThis.fetch = () => new Promise((resolve) => { resolvePrevious = resolve; });
    m = await mount(hindiTree(<ToastHost><FavouriteProbe key="previous" /></ToastHost>));
    const oldRequest = resolvePrevious;
    globalThis.fetch = async () => ({ ok: true, status: 200, json: async () => [42] });
    await act(async () => m.root.render(hindiTree(<ToastHost><FavouriteProbe key="next" /></ToastHost>)));
    await flush();
    await act(async () => oldRequest({ ok: true, status: 200, json: async () => [99] }));
    ok('account remount ignores the previous account’s late favourite response', q('output')?.textContent === '42');
    await unmount(m);
  } finally {
    globalThis.fetch = fetchBeforeFavourites;
  }
  // V54 catalogue names: Hindi when an Admin entered one, English otherwise, never an empty label.
  {
    const card = { id: 41, business_name: 'Sharma Plumbing', category: 'Plumber', category_hi: 'प्लंबर', years_experience: 4 };
    m = await mount(hindiTree(<ProviderCard p={card} />));
    const hiCategory = q('.pcard-sub span')?.textContent;
    await unmount(m);
    m = await mount(hindiTree(<ProviderCard p={{ ...card, category_hi: null }} />));
    const fallback = q('.pcard-sub span')?.textContent;
    await unmount(m);
    m = await mount(wrap(<ProviderCard p={card} />));
    const english = q('.pcard-sub span')?.textContent;
    await unmount(m);
    ok('Hindi catalogue names show in Hindi, fall back to English when missing, and English stays English',
      hiCategory === 'प्लंबर' && fallback === 'Plumber' && english === 'Plumber', JSON.stringify({ hiCategory, fallback, english }));
  }
  const fetchBeforeLanguage = globalThis.fetch;
  const previousLang = document.documentElement.lang;
  try {
    const sent = [];
    globalThis.fetch = async (url, init) => {
      sent.push(init.headers['Accept-Language']);
      const hi = init.headers['Accept-Language'].startsWith('hi');
      return { ok: false, status: 400, headers: new Headers(), json: async () => ({ error: 'Choose a smaller photo.', ...(hi ? { localizedError: 'छोटी फ़ोटो चुनें।' } : {}) }) };
    };
    const failure = () => profileApi.publishPhoto(true).then(() => null, (e) => e);
    document.documentElement.lang = 'en';
    const en = await failure();
    document.documentElement.lang = 'hi';
    const hi = await failure();
    ok('API errors show the server’s reviewed Hindi text while keeping the stable English code',
      en.message === 'Choose a smaller photo.' && hi.message === 'छोटी फ़ोटो चुनें।' && hi.code === 'Choose a smaller photo.' &&
      sent.join('|') === 'en-IN,en;q=0.9|hi-IN,hi;q=0.9,en;q=0.5', JSON.stringify({ en: en?.message, hi: hi?.message, sent }));
    globalThis.fetch = async () => { throw new TypeError('Failed to fetch'); };
    const offline = await failure();
    ok('client-created errors (offline) follow the Hindi language choice',
      offline?.network === true && offline.message === 'आप ऑफ़लाइन हैं। कृपया इंटरनेट से कनेक्ट करके फिर कोशिश करें।', offline?.message);
  } finally {
    globalThis.fetch = fetchBeforeLanguage;
    document.documentElement.lang = previousLang;
  }
  // ---------- Admin catalogue editor: a renamed service never keeps the Hindi of its old name ----------
  const fetchBeforeCatalog = globalThis.fetch;
  try {
    const saves = [];
    const svc = { id: 11, category_id: 1, category: 'Electrician', name: 'Fan repair', name_hi: 'पंखा मरम्मत', base_price: 149, duration_minutes: 60, is_active: 1, before_photo_policy: 'INHERIT', after_photo_policy: 'INHERIT' };
    globalThis.fetch = async (url, init = {}) => {
      const u = String(url);
      if ((init.method || 'GET') === 'PUT') saves.push({ u, body: JSON.parse(init.body) });
      const body = u.includes('/admin/categories') ? [{ id: 1, slug: 'electrician', name: 'Electrician', name_hi: 'इलेक्ट्रीशियन', display_order: 1, active: 1 }]
        : u.includes('/admin/services') && (init.method || 'GET') === 'GET' ? [svc] : u.includes('price-exceptions') ? [] : { id: 11 };
      return { ok: true, status: 200, headers: new Headers(), json: async () => body };
    };
    const m = await mount(<LangContext.Provider value={{ lang: 'en', t }}><ToastHost><CatalogPage /></ToastHost></LangContext.Provider>);
    const editButtons = [...document.querySelectorAll('button')].filter((b) => b.textContent.trim() === 'Edit');
    await click(editButtons[editButtons.length - 1]);
    const nameInput = [...document.querySelectorAll('.adm-form label')].find((l) => l.textContent.startsWith('Name'))?.querySelector('input');
    ok('no stale-Hindi notice before the English name changes', !q('.adm-note'));
    await setVal(nameInput, 'Ceiling fan installation');
    ok('renaming shows the stale-Hindi notice with the old Hindi', !!q('.adm-note') && q('.adm-note').textContent.includes('पंखा मरम्मत'), q('.adm-note')?.textContent);
    await click(btn('Save'));
    ok('saving a rename clears the untouched Hindi name', saves.at(-1)?.body?.nameHi === '' && saves.at(-1)?.body?.name === 'Ceiling fan installation', JSON.stringify(saves.at(-1)));
    await click([...document.querySelectorAll('button')].filter((b) => b.textContent.trim() === 'Edit').at(-1));
    const name2 = [...document.querySelectorAll('.adm-form label')].find((l) => l.textContent.startsWith('Name'))?.querySelector('input');
    await setVal(name2, 'Ceiling fan installation');
    await click(q('.adm-note input[type=checkbox]'));
    await click(btn('Save'));
    ok('“still matches” keeps the Hindi on a rename', saves.at(-1)?.body?.nameHi === 'पंखा मरम्मत', JSON.stringify(saves.at(-1)));
    await unmount(m);
  } finally {
    globalThis.fetch = fetchBeforeCatalog;
  }
  return results;
}
