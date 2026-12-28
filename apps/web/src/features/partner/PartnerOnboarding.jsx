import React, { useEffect, useMemo, useRef, useState } from 'react';
import { BadgeCheck, Check, ChevronLeft, ChevronRight, Clock, HardHat, MapPin, Search, ShieldCheck, Star } from 'lucide-react';
import { catalogApi, providerApi, scheduleApi } from '../../shared/api.js';
import { go } from '../../shared/router.js';
import { Empty, Spinner, loc, money, useT, useToast } from '../../shared/ui.jsx';
import { MODEL_HELP, MODEL_LABELS, STEPS, applicationBody, defaultOffer, emptyDraft, firstOpenStep, offerProblems, stepProblem, MAX_CATEGORIES } from './onboardingRules.js';
import './onboarding.css';

const WEEKDAYS = [['Mon', 'सोम'], ['Tue', 'मंगल'], ['Wed', 'बुध'], ['Thu', 'गुरु'], ['Fri', 'शुक्र'], ['Sat', 'शनि'], ['Sun', 'रवि']];

/**
 * Dialoo Partner onboarding (steps 3-10; steps 1-2 are account creation and the registration OTP).
 * Every "Next" saves the draft on the server, so a partner resumes where they stopped, even on another device.
 */
export default function PartnerOnboarding({ user, onNeedLogin, onLocate }) {
  const t = useT(); const toast = useToast();
  const [state, setState] = useState('loading'); // loading | wizard | submitted | exists
  const [step, setStep] = useState(3);
  const [draft, setDraft] = useState(emptyDraft);
  const [categories, setCategories] = useState([]);
  const [cities, setCities] = useState([]);
  const [catalog, setCatalog] = useState([]);
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const [result, setResult] = useState(null);
  const [savedAt, setSavedAt] = useState(null);
  const heading = useRef(null);

  useEffect(() => {
    if (!user) return undefined;
    let active = true;
    Promise.all([providerApi.onboarding(), catalogApi.categories(), catalogApi.cities()]).then(async ([progress, cats, cityRows]) => {
      if (!active) return;
      setCategories(cats); setCities(cityRows);
      if (progress.provider) { setState('exists'); return; }
      let next = { ...emptyDraft(), city: cityRows[0]?.name || '' };
      if (progress.data) next = { ...next, ...progress.data };
      let rows = [];
      if (next.categoryIds.length) rows = await providerApi.catalog(next.categoryIds).catch(() => []);
      if (!active) return;
      setDraft(next); setCatalog(rows);
      setStep(progress.step ? Math.min(progress.step, firstOpenStep(next, rows)) : 3);
      setSavedAt(progress.updated_at || null);
      setState('wizard');
    }).catch((failure) => { if (active) { setError(failure.message); setState('wizard'); } });
    return () => { active = false; };
  }, [user]);

  // The catalogue follows the chosen categories; services of a removed category drop out of the draft.
  const loadCatalog = async (categoryIds) => {
    const rows = categoryIds.length ? await providerApi.catalog(categoryIds) : [];
    setCatalog(rows);
    const ids = new Set(rows.map((s) => s.id));
    setDraft((d) => ({ ...d, serviceIds: d.serviceIds.filter((id) => ids.has(id)) }));
    return rows;
  };

  useEffect(() => { heading.current?.focus(); window.scrollTo?.(0, 0); }, [step]);

  if (!user) return <Empty icon={<HardHat size={26} aria-hidden="true" />} title={t('Sign in to become a Dialoo Partner', 'Dialoo पार्टनर बनने के लिए साइन इन करें')} action={<button className="btn primary" onClick={onNeedLogin}>{t('Sign in', 'साइन इन')}</button>} />;
  if (state === 'loading') return <Spinner />;
  if (state === 'exists') return <Empty icon={<BadgeCheck size={26} aria-hidden="true" />} title={t('Your partner application is already submitted', 'आपका पार्टनर आवेदन पहले से जमा है')} action={<button className="btn primary" onClick={() => go('/pro')}>{t('Open Dialoo Partner dashboard', 'Dialoo पार्टनर डैशबोर्ड')}</button>} />;
  if (state === 'submitted') return <Submitted result={result} />;

  const set = (changes) => setDraft((d) => ({ ...d, ...changes }));
  const persist = async (nextStep, data = draft) => {
    try { await providerApi.saveOnboarding(nextStep, data); setSavedAt(new Date().toISOString()); }
    catch (failure) { if (!failure.network) throw failure; } // offline: the step still advances; it is saved next time
  };
  const next = async () => {
    const problem = stepProblem(step, draft, catalog);
    if (problem) { setError(t(problem[0], problem[1])); return; }
    setError(''); setBusy(true);
    try {
      let data = draft;
      if (step === 4) await loadCatalog(draft.categoryIds);
      if (step === 5) { // every selected service gets an offer to price, starting from the Admin's reference
        const offers = { ...draft.offers };
        catalog.filter((s) => draft.serviceIds.includes(s.id)).forEach((s) => { if (!offers[s.id]) offers[s.id] = defaultOffer(s); });
        data = { ...draft, offers }; setDraft(data);
      }
      await persist(step + 1, data);
      setStep(step + 1);
    } catch (failure) { setError(failure.message); } finally { setBusy(false); }
  };
  const back = () => { setError(''); setStep(Math.max(3, step - 1)); };
  const submit = async () => {
    for (let s = 3; s <= 8; s += 1) {
      const problem = stepProblem(s, draft, catalog);
      if (problem) { setStep(s); setError(t(problem[0], problem[1])); return; }
    }
    setBusy(true); setError('');
    try {
      const r = await providerApi.apply(applicationBody(draft, catalog));
      try { await scheduleApi.save(draft.schedule); } catch { /* hours can be set from the dashboard */ }
      setResult(r); setState('submitted');
      toast(t('Application submitted', 'आवेदन जमा हुआ'), 'ok');
    } catch (failure) { setError(failure.message); } finally { setBusy(false); }
  };

  const current = STEPS.find((s) => s.n === step);
  return (
    <div className="onb">
      <Progress step={step} onJump={(n) => { if (n < step) { setError(''); setStep(n); } }} />
      <section className="card onb-card" aria-labelledby="onb-title">
        <p className="onb-kicker">{t('Step', 'चरण')} {step} {t('of', '/')} 10</p>
        <h1 id="onb-title" className="page-title" tabIndex={-1} ref={heading}>{t(current.en, current.hi)}</h1>
        {step === 3 && <Business draft={draft} set={set} />}
        {step === 4 && <Categories draft={draft} set={set} categories={categories} />}
        {step === 5 && <Services draft={draft} set={set} catalog={catalog} />}
        {step === 6 && <Pricing draft={draft} set={set} catalog={catalog} />}
        {step === 7 && <Location draft={draft} set={set} cities={cities} onLocate={onLocate} />}
        {step === 8 && <Verification draft={draft} set={set} catalog={catalog} />}
        {step === 9 && <Review draft={draft} catalog={catalog} categories={categories} onEdit={(n) => setStep(n)} />}
        {error && <p className="error" role="alert">{error}</p>}
        <div className="onb-actions">
          {step > 3 && <button type="button" className="btn ghost" onClick={back} disabled={busy}><ChevronLeft size={16} aria-hidden="true" /> {t('Back', 'वापस')}</button>}
          <span className="grow" />
          {step < 9 && <button type="button" className="btn primary" onClick={next} disabled={busy}>{busy ? t('Saving…', 'सेव हो रहा है…') : <>{t('Save & continue', 'सेव करें और आगे बढ़ें')} <ChevronRight size={16} aria-hidden="true" /></>}</button>}
          {step === 9 && <button type="button" className="btn primary" onClick={submit} disabled={busy}>{busy ? t('Submitting…', 'जमा हो रहा है…') : t('Submit for review', 'रिव्यू के लिए भेजें')}</button>}
        </div>
        {savedAt && <p className="muted small onb-saved" role="status">{t('Progress saved. You can continue later from any device.', 'प्रगति सेव है। आप किसी भी डिवाइस से बाद में जारी रख सकते हैं।')}</p>}
      </section>
    </div>
  );
}

function Progress({ step, onJump }) {
  const t = useT();
  const all = [{ n: 1, en: 'Account', hi: 'अकाउंट' }, { n: 2, en: 'OTP', hi: 'OTP' }, ...STEPS];
  return <nav className="onb-progress" aria-label={t('Onboarding progress', 'ऑनबोर्डिंग प्रगति')}>
    <div className="onb-bar" aria-hidden="true"><span style={{ width: `${((step - 1) / 9) * 100}%` }} /></div>
    <ol>{all.map((s) => {
      const done = s.n < step; const on = s.n === step;
      return <li key={s.n} className={`${done ? 'done' : ''} ${on ? 'on' : ''}`} aria-current={on ? 'step' : undefined}>
        <button type="button" disabled={!done || s.n < 3} onClick={() => onJump(s.n)}>
          <span className="dot">{done ? <Check size={13} aria-hidden="true" /> : s.n}</span>
          <span className="lbl">{t(s.en, s.hi)}</span>
        </button>
      </li>;
    })}</ol>
  </nav>;
}

function Business({ draft, set }) {
  const t = useT();
  return <>
    <p className="muted">{t('Customers see this on your profile.', 'ग्राहक यह आपकी प्रोफ़ाइल पर देखेंगे।')}</p>
    <div className="field"><label htmlFor="onb-name">{t('Business / your full name', 'व्यवसाय / आपका पूरा नाम')} <span className="req">*</span></label>
      <input id="onb-name" maxLength={160} value={draft.businessName} onChange={(e) => set({ businessName: e.target.value })} placeholder="Ramesh Electrical Works" autoComplete="organization" /></div>
    <div className="field"><label htmlFor="onb-exp">{t('Total experience (years)', 'कुल अनुभव (साल)')}</label>
      <input id="onb-exp" type="number" inputMode="numeric" min="0" max="70" value={draft.yearsExperience} onChange={(e) => set({ yearsExperience: e.target.value })} /></div>
    <div className="field"><label htmlFor="onb-about">{t('About your work', 'अपने काम के बारे में')}</label>
      <textarea id="onb-about" rows="4" maxLength={1000} value={draft.description} onChange={(e) => set({ description: e.target.value })} placeholder={t('What you do, tools you carry, languages you speak…', 'आप क्या करते हैं, कौन से औज़ार रखते हैं, कौन सी भाषाएँ बोलते हैं…')} />
      <small className="muted">{(draft.description || '').length}/1000</small></div>
  </>;
}

function Categories({ draft, set, categories }) {
  const t = useT();
  const [q, setQ] = useState('');
  const shown = categories.filter((c) => !q || `${c.name} ${c.name_hi || ''}`.toLowerCase().includes(q.toLowerCase()));
  const toggle = (id) => {
    const on = draft.categoryIds.includes(id);
    if (!on && draft.categoryIds.length >= MAX_CATEGORIES) return;
    const categoryIds = on ? draft.categoryIds.filter((x) => x !== id) : [...draft.categoryIds, id];
    const primaryCategoryId = categoryIds.includes(draft.primaryCategoryId) ? draft.primaryCategoryId : categoryIds[0] ?? null;
    set({ categoryIds, primaryCategoryId });
  };
  return <>
    <p className="muted">{t('Pick every kind of work you do. You can change this later.', 'आप जो भी काम करते हैं, सब चुनें। बाद में बदल सकते हैं।')} {t('Up to 10.', 'अधिकतम 10।')}</p>
    <SearchBox value={q} onChange={setQ} label={t('Search categories', 'श्रेणी खोजें')} />
    <div className="onb-grid" role="group" aria-label={t('Categories', 'श्रेणियाँ')}>
      {shown.map((c) => {
        const on = draft.categoryIds.includes(c.id); const primary = draft.primaryCategoryId === c.id;
        return <div key={c.id} className={`onb-tile ${on ? 'on' : ''}`}>
          <button type="button" className="onb-tile-main" aria-pressed={on} onClick={() => toggle(c.id)}>
            <span className="ico" aria-hidden="true">{c.icon || '🛠️'}</span><span>{loc(t, c)}</span>{on && <Check size={16} className="tick" aria-hidden="true" />}
          </button>
          {on && <button type="button" className={`onb-primary ${primary ? 'on' : ''}`} aria-pressed={primary} onClick={() => set({ primaryCategoryId: c.id })}>
            <Star size={13} aria-hidden="true" fill={primary ? 'currentColor' : 'none'} /> {primary ? t('Main category', 'मुख्य श्रेणी') : t('Make main', 'मुख्य बनाएँ')}
          </button>}
        </div>;
      })}
    </div>
    <p className="muted small">{draft.categoryIds.length} {t('selected', 'चुनी गईं')}</p>
  </>;
}

function Services({ draft, set, catalog }) {
  const t = useT();
  const [q, setQ] = useState('');
  const groups = useMemo(() => {
    const map = new Map();
    catalog.filter((s) => !q || `${s.name} ${s.name_hi || ''}`.toLowerCase().includes(q.toLowerCase()))
      .forEach((s) => { if (!map.has(s.category_id)) map.set(s.category_id, { name: s.category, name_hi: s.category_hi, icon: s.category_icon, items: [] }); map.get(s.category_id).items.push(s); });
    return [...map.entries()];
  }, [catalog, q]);
  const toggle = (id) => set({ serviceIds: draft.serviceIds.includes(id) ? draft.serviceIds.filter((x) => x !== id) : [...draft.serviceIds, id] });
  if (!catalog.length) return <p className="muted">{t('No services are available in these categories yet. Go back and choose other categories.', 'इन श्रेणियों में अभी कोई सेवा नहीं है। वापस जाकर दूसरी श्रेणी चुनें।')}</p>;
  return <>
    <p className="muted">{t('Choose the services you offer from the Dialoo catalogue.', 'Dialoo कैटलॉग से वे सेवाएँ चुनें जो आप देते हैं।')}</p>
    <SearchBox value={q} onChange={setQ} label={t('Search services', 'सेवा खोजें')} />
    {groups.map(([id, g]) => {
      const all = g.items.every((s) => draft.serviceIds.includes(s.id));
      return <fieldset key={id} className="onb-group">
        <legend><span aria-hidden="true">{g.icon}</span> {loc(t, g)}
          <button type="button" className="link small" onClick={() => {
            const ids = g.items.map((s) => s.id);
            set({ serviceIds: all ? draft.serviceIds.filter((x) => !ids.includes(x)) : [...new Set([...draft.serviceIds, ...ids])] });
          }}>{all ? t('Clear all', 'सब हटाएँ') : t('Select all', 'सब चुनें')}</button></legend>
        {g.items.map((s) => <label key={s.id} className={`onb-check ${draft.serviceIds.includes(s.id) ? 'on' : ''}`}>
          <input type="checkbox" checked={draft.serviceIds.includes(s.id)} onChange={() => toggle(s.id)} />
          <span><b>{loc(t, s)}</b>{s.requires_qualification ? <em className="onb-badge"><ShieldCheck size={12} aria-hidden="true" /> {t('Needs verification', 'सत्यापन ज़रूरी')}</em> : null}
            {s.description && <small className="muted">{loc(t, s, 'description')}</small>}</span>
        </label>)}
      </fieldset>;
    })}
    <p className="muted small">{draft.serviceIds.length} {t('services selected', 'सेवाएँ चुनी गईं')}</p>
  </>;
}

export function OfferFields({ service, offer, onChange, idPrefix, showEnabled = true }) {
  const t = useT();
  const problems = offerProblems(service, offer);
  const err = (field) => problems.find((p) => p[0] === field);
  const inspection = offer.pricingModel === 'INSPECTION' || offer.pricingModel === 'CUSTOM_QUOTE';
  const id = (f) => `${idPrefix}-${f}`;
  const help = MODEL_HELP[offer.pricingModel];
  const message = (field) => { const p = err(field); return p ? <small className="lg-ferr" id={id(`${field}-err`)}>{t(p[1], p[2])}</small> : null; };
  return <div className="offer-fields">
    <div className="two">
      <div className="field"><label htmlFor={id('model')}>{t('Pricing model', 'मूल्य तरीका')}</label>
        <select id={id('model')} value={offer.pricingModel} onChange={(e) => onChange({ pricingModel: e.target.value, ...(e.target.value === 'INSPECTION' || e.target.value === 'CUSTOM_QUOTE' ? { visitCharge: '0' } : {}) })}>
          {(service.allowed_pricing_models || ['FIXED']).map((m) => <option key={m} value={m}>{t(...MODEL_LABELS[m])}</option>)}
        </select></div>
      <div className="field"><label htmlFor={id('price')}>{inspection ? t('Visit / inspection fee (₹)', 'विज़िट / जाँच शुल्क (₹)') : offer.pricingModel === 'PER_HOUR' ? t('Rate per hour (₹)', 'प्रति घंटा दर (₹)') : offer.pricingModel === 'PER_UNIT' ? `${t('Rate per', 'दर प्रति')} ${service.unit_label || t('unit', 'यूनिट')} (₹)` : t('Price (₹)', 'कीमत (₹)')}</label>
        <input id={id('price')} type="number" inputMode="decimal" min="0" step="0.01" value={offer.price} aria-invalid={!!err('price')} aria-describedby={err('price') ? id('price-err') : undefined} onChange={(e) => onChange({ price: e.target.value })} />
        {message('price')}</div>
    </div>
    {help && <p className="muted small onb-help">{t(help[0], help[1])}</p>}
    {(service.min_partner_price != null || service.max_partner_price != null || service.recommended_partner_price != null) && <p className="small onb-range">
      {service.recommended_partner_price != null && <>{t('Dialoo reference', 'Dialoo संदर्भ')} {money(service.recommended_partner_price)} · </>}
      {t('Allowed', 'अनुमत')} {service.min_partner_price == null ? '—' : money(service.min_partner_price)} – {service.max_partner_price == null ? '—' : money(service.max_partner_price)}
    </p>}
    <div className="two">
      {!inspection && <div className="field"><label htmlFor={id('visit')}>{t('Visit charge (₹)', 'विज़िट शुल्क (₹)')}</label>
        <input id={id('visit')} type="number" inputMode="decimal" min="0" max="5000" step="1" value={offer.visitCharge} aria-invalid={!!err('visitCharge')} onChange={(e) => onChange({ visitCharge: e.target.value })} />
        {message('visitCharge')}</div>}
      <div className="field"><label htmlFor={id('duration')}>{t('Usual duration (minutes)', 'सामान्य समय (मिनट)')}</label>
        <input id={id('duration')} type="number" inputMode="numeric" min="5" max="10080" value={offer.durationMinutes} aria-invalid={!!err('durationMinutes')} onChange={(e) => onChange({ durationMinutes: e.target.value })} />
        {message('durationMinutes')}</div>
      <div className="field"><label htmlFor={id('exp')}>{t('Experience in this service (years)', 'इस सेवा का अनुभव (साल)')}</label>
        <input id={id('exp')} type="number" inputMode="numeric" min="0" max="70" value={offer.experienceYears} aria-invalid={!!err('experienceYears')} onChange={(e) => onChange({ experienceYears: e.target.value })} />
        {message('experienceYears')}</div>
    </div>
    <label className="check"><input type="checkbox" checked={!!offer.materialsIncluded} onChange={(e) => onChange({ materialsIncluded: e.target.checked })} /> {t('Materials / spare parts included in the price', 'सामान / स्पेयर पार्ट्स कीमत में शामिल')}</label>
    <div className="field"><label htmlFor={id('notes')}>{t('Notes for customers', 'ग्राहकों के लिए नोट')}</label>
      <textarea id={id('notes')} rows="2" maxLength={500} value={offer.notes} onChange={(e) => onChange({ notes: e.target.value })} placeholder={t('What is included, what is not…', 'क्या शामिल है, क्या नहीं…')} /></div>
    {showEnabled && <label className="check"><input type="checkbox" checked={offer.enabled !== false} onChange={(e) => onChange({ enabled: e.target.checked })} /> {t('Accept bookings for this service', 'इस सेवा के लिए बुकिंग लें')}</label>}
  </div>;
}

function Pricing({ draft, set, catalog }) {
  const t = useT();
  const chosen = catalog.filter((s) => draft.serviceIds.includes(s.id));
  const update = (id, changes) => set({ offers: { ...draft.offers, [id]: { ...(draft.offers[id] || defaultOffer(catalog.find((s) => s.id === id))), ...changes } } });
  return <>
    <p className="muted">{t('Set your own price for every service. Price changes later apply only to new bookings. Taxes and any platform fee are shown separately to customers.', 'हर सेवा की अपनी कीमत तय करें। बाद में बदली गई कीमत सिर्फ़ नई बुकिंग पर लागू होगी। टैक्स और प्लेटफ़ॉर्म शुल्क ग्राहक को अलग से दिखते हैं।')}</p>
    {chosen.map((s) => {
      const offer = draft.offers[s.id] || defaultOffer(s);
      const bad = offerProblems(s, offer).length > 0;
      return <details key={s.id} className={`onb-offer ${bad ? 'bad' : ''}`} open={bad || chosen.length <= 3}>
        <summary><b>{loc(t, s)}</b><span className="muted small">{loc(t, s, 'category')}</span>
          <span className="grow" /><b>{offer.price === '' ? '—' : money(offer.price)}</b><span className="muted small">{t(...MODEL_LABELS[offer.pricingModel] || ['', ''])}</span></summary>
        <OfferFields service={s} offer={offer} idPrefix={`onb-${s.id}`} onChange={(c) => update(s.id, c)} />
      </details>;
    })}
  </>;
}

function Location({ draft, set, cities, onLocate }) {
  const t = useT();
  const [locBusy, setLocBusy] = useState(false);
  const here = async () => {
    setLocBusy(true);
    try { const r = await onLocate(); set({ address: r?.place?.address && !draft.address ? r.place.address : draft.address, latitude: r?.pos?.lat ?? null, longitude: r?.pos?.lng ?? null }); }
    catch { /* the shell shows why */ } finally { setLocBusy(false); }
  };
  const setDay = (weekday, changes) => set({ schedule: draft.schedule.map((d) => (d.weekday === weekday ? { ...d, ...changes } : d)) });
  return <>
    <div className="two">
      <div className="field"><label htmlFor="onb-city">{t('City', 'शहर')} <span className="req">*</span></label>
        <select id="onb-city" value={draft.city} onChange={(e) => set({ city: e.target.value })}>{cities.map((c) => <option key={c.id} value={c.name}>{loc(t, c)}</option>)}</select></div>
      <div className="field"><label htmlFor="onb-radius">{t('I travel up to (km)', 'मैं इतनी दूर तक जाता हूँ (किमी)')}</label>
        <input id="onb-radius" type="number" inputMode="decimal" min="0.5" max="100" step="0.5" value={draft.serviceRadiusKm} onChange={(e) => set({ serviceRadiusKm: e.target.value })} /></div>
    </div>
    <div className="field"><label htmlFor="onb-address">{t('Shop / work address', 'दुकान / काम का पता')} <span className="req">*</span></label>
      <input id="onb-address" maxLength={500} value={draft.address} onChange={(e) => set({ address: e.target.value })} autoComplete="street-address" />
      <button type="button" className="chip locate-chip" disabled={locBusy} onClick={here}><MapPin size={15} aria-hidden="true" /> {draft.latitude ? t('Location saved (tap to update)', 'लोकेशन सेव (अपडेट के लिए टैप)') : t('Use my current location', 'मेरी मौजूदा लोकेशन लें')}</button></div>
    <fieldset className="onb-group"><legend><Clock size={15} aria-hidden="true" /> {t('Working hours', 'काम का समय')}</legend>
      {draft.schedule.map((d) => <div key={d.weekday} className="onb-day">
        <label className="check"><input type="checkbox" checked={d.opens !== null} onChange={(e) => setDay(d.weekday, e.target.checked ? { opens: '09:00', closes: '18:00' } : { opens: null, closes: null })} /> {t(...WEEKDAYS[d.weekday - 1])}</label>
        {d.opens !== null ? <span className="row gap">
          <input type="time" aria-label={`${t(...WEEKDAYS[d.weekday - 1])} ${t('opens', 'खुलता है')}`} value={d.opens} onChange={(e) => setDay(d.weekday, { opens: e.target.value })} />
          <span aria-hidden="true">–</span>
          <input type="time" aria-label={`${t(...WEEKDAYS[d.weekday - 1])} ${t('closes', 'बंद होता है')}`} value={d.closes || ''} onChange={(e) => setDay(d.weekday, { closes: e.target.value })} />
        </span> : <span className="muted small">{t('Closed', 'बंद')}</span>}
      </div>)}
    </fieldset>
    <label className="check"><input type="checkbox" checked={!!draft.emergencyAvailable} onChange={(e) => set({ emergencyAvailable: e.target.checked })} /> {t('I can take emergency calls', 'मैं इमरजेंसी कॉल ले सकता हूँ')}</label>
  </>;
}

function Verification({ draft, set, catalog }) {
  const t = useT();
  const needs = catalog.filter((s) => draft.serviceIds.includes(s.id) && s.requires_qualification);
  return <>
    <ul className="onb-verify">
      <li className="done"><Check size={16} aria-hidden="true" /> <span><b>{t('Mobile number', 'मोबाइल नंबर')}</b><small className="muted">{t('Verified with OTP when you created your account.', 'अकाउंट बनाते समय OTP से सत्यापित।')}</small></span></li>
      <li><ShieldCheck size={16} aria-hidden="true" /> <span><b>{t('Identity (KYC)', 'पहचान (KYC)')}</b><small className="muted">{t('The Dialoo team verifies your identity during review and may call you for documents. Your profile goes live only after approval.', 'Dialoo टीम रिव्यू के दौरान आपकी पहचान जाँचेगी और दस्तावेज़ों के लिए कॉल कर सकती है। अप्रूवल के बाद ही प्रोफ़ाइल लाइव होगी।')}</small></span></li>
      {needs.length > 0 && <li><BadgeCheck size={16} aria-hidden="true" /> <span><b>{t('Service qualifications', 'सेवा योग्यता')}</b>
        <small className="muted">{t('These services can be booked only after Dialoo verifies your qualification:', 'इन सेवाओं की बुकिंग Dialoo के आपकी योग्यता जाँचने के बाद ही होगी:')} {needs.map((s) => loc(t, s)).join(', ')}</small></span></li>}
    </ul>
    {needs.length > 0 && <label className="check"><input type="checkbox" checked={!!draft.qualificationDeclared} onChange={(e) => set({ qualificationDeclared: e.target.checked })} /> {t('I hold the required licences or certificates for these services and will share them when Dialoo asks.', 'इन सेवाओं के लिए ज़रूरी लाइसेंस या प्रमाणपत्र मेरे पास हैं और Dialoo के माँगने पर मैं दिखाऊँगा।')}</label>}
    <label className="check"><input type="checkbox" checked={!!draft.termsAccepted} onChange={(e) => set({ termsAccepted: e.target.checked })} /> {t('I accept the', 'मैं स्वीकार करता हूँ')} <a href="#/terms?tab=partner" target="_blank" rel="noreferrer">{t('Dialoo Partner Terms', 'Dialoo पार्टनर शर्तें')}</a>.</label>
  </>;
}

function Review({ draft, catalog, categories, onEdit }) {
  const t = useT();
  const chosen = catalog.filter((s) => draft.serviceIds.includes(s.id));
  const cats = categories.filter((c) => draft.categoryIds.includes(c.id));
  const Edit = ({ n }) => <button type="button" className="link small" onClick={() => onEdit(n)}>{t('Edit', 'बदलें')}</button>;
  return <div className="onb-review">
    <section><h3>{t('Business', 'व्यवसाय')} <Edit n={3} /></h3><p><b>{draft.businessName}</b> · {draft.yearsExperience || 0} {t('years', 'साल')}</p>{draft.description && <p className="muted">{draft.description}</p>}</section>
    <section><h3>{t('Categories', 'श्रेणियाँ')} <Edit n={4} /></h3><p>{cats.map((c) => <span key={c.id} className="chip on-soft">{c.icon} {loc(t, c)}{c.id === draft.primaryCategoryId ? ` · ${t('main', 'मुख्य')}` : ''}</span>)}</p></section>
    <section><h3>{t('Services & prices', 'सेवाएँ और कीमतें')} <Edit n={6} /></h3>
      <table className="onb-table"><tbody>{chosen.map((s) => { const o = draft.offers[s.id] || defaultOffer(s); return <tr key={s.id}>
        <td>{loc(t, s)}{o.enabled === false && <small className="muted"> · {t('off', 'बंद')}</small>}</td><td className="muted small">{t(...MODEL_LABELS[o.pricingModel])}</td>
        <td className="num"><b>{money(o.price)}</b>{Number(o.visitCharge) > 0 && <small className="muted"> + {money(o.visitCharge)} {t('visit', 'विज़िट')}</small>}</td></tr>; })}</tbody></table></section>
    <section><h3>{t('Location & hours', 'लोकेशन और समय')} <Edit n={7} /></h3><p>{draft.address}, {draft.city} · {t('up to', 'अधिकतम')} {draft.serviceRadiusKm} km</p>
      <p className="muted small">{draft.schedule.filter((d) => d.opens).map((d) => `${t(...WEEKDAYS[d.weekday - 1])} ${d.opens}–${d.closes}`).join(' · ')}</p></section>
    <p className="muted small">{t('After you submit, the Dialoo team reviews your profile. You will get a notification when it is approved.', 'जमा करने के बाद Dialoo टीम आपकी प्रोफ़ाइल जाँचेगी। अप्रूव होने पर आपको सूचना मिलेगी।')}</p>
  </div>;
}

function Submitted({ result }) {
  const t = useT();
  return <div className="onb">
    <Progress step={10} onJump={() => {}} />
    <section className="card onb-card onb-done">
      <BadgeCheck size={40} aria-hidden="true" />
      <h1 className="page-title">{t('Application submitted', 'आवेदन जमा हुआ')}</h1>
      <p>{t('Your Dialoo ID', 'आपका Dialoo ID')}: <b>{result?.publicId}</b></p>
      <p className="onb-status"><span className="badge amber">{t('Under review', 'रिव्यू में')}</span> {t('You can set up your dashboard now. Bookings start after approval.', 'आप अभी डैशबोर्ड तैयार कर सकते हैं। बुकिंग अप्रूवल के बाद शुरू होगी।')}</p>
      <button className="btn primary" onClick={() => go('/pro')}>{t('Open Dialoo Partner dashboard', 'Dialoo पार्टनर डैशबोर्ड')}</button>
    </section>
  </div>;
}

function SearchBox({ value, onChange, label }) {
  return <label className="onb-search"><Search size={16} aria-hidden="true" /><span className="sr-only">{label}</span>
    <input type="search" value={value} onChange={(e) => onChange(e.target.value)} placeholder={label} /></label>;
}
