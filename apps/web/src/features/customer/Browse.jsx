import React, { useEffect, useState } from 'react';
import { catalogApi } from '../../shared/api.js';
import { go } from '../../shared/router.js';
import { Empty, Spinner, loc, money, rateLabel, useT } from '../../shared/ui.jsx';
import { ProviderAvatar, ProviderCard } from '../../shared/parts.jsx';
import { BadgeCheck, ChevronLeft, ChevronRight, Clock, MapPin, SearchX, Siren, Star, Zap } from 'lucide-react';
import { MODEL_LABELS } from '../partner/onboardingRules.js';
import '../partner/onboarding.css';
import { CategoryIcon } from '../../shared/icons.jsx';
import { useLocation } from '../../shared/location/locationContext.js';
import { ServiceabilityNotice } from '../../shared/location/LocationSelector.jsx';

export default function Browse({ query, city, favs, onFav, onBook, userPos }) {
  const t = useT(); const { store, pos, outside } = useLocation(); const [catSvc, setCatSvc] = useState(null);
  const [cats, setCats] = useState([]); const [rows, setRows] = useState(null); const [err, setErr] = useState(''); const [retry, setRetry] = useState(0);
  const [f, setF] = useState({ available: query.available === '1', verified: false, rating: false, emergency: false, experience: false });
  const [sort, setSort] = useState(query.sort || (userPos ? 'nearest' : 'best'));
  useEffect(() => { if (userPos && !query.sort) setSort((cur) => (cur === 'best' ? 'nearest' : cur)); }, [!!userPos]); // eslint-disable-line
  const [page, setPage] = useState(0);
  const cat = query.cat || ''; const q = query.q || '';
  const [serviceCatalog, setServiceCatalog] = useState(null);
  const serviceId = Number(query.service) || undefined;
  useEffect(() => {
    let live = true;
    if (cat) catalogApi.services(cat).then((services) => {
      if (live) setServiceCatalog({ cat, services });
    }).catch(() => {});
    return () => { live = false; };
  }, [cat]);
  useEffect(() => { catalogApi.categories().then(setCats).catch(() => {}); }, []);
  // category-level availability for the selected place: "service not offered here yet" vs "nobody online right now" (one cheap DB call, no Google API)
  useEffect(() => {
    setCatSvc(null);
    if (!cat || !pos || outside) return undefined;
    let live = true;
    store.verify(pos, cat).then((r) => { if (live) setCatSvc(r); });
    return () => { live = false; };
  }, [cat, pos?.lat, pos?.lng, outside]); // eslint-disable-line
  useEffect(() => { setPage(0); }, [cat, serviceId, q, sort, f, city?.id, pos?.lat, pos?.lng, userPos?.lat, userPos?.lng]);
  useEffect(() => {
    if (outside) { setRows([]); setErr(''); return undefined; }         // nothing is requested (or faked) for a place Dialoo does not cover
    let live = true;                                                    // an answer for an earlier location / filter never replaces the current one
    setRows(null); setErr('');
    catalogApi.providers({
      categorySlug: cat, serviceId, q, minExperience: f.experience ? 5 : undefined, cityId: city?.id, available: f.available || undefined, verified: f.verified || undefined, emergency: f.emergency || undefined,
      minRating: f.rating ? 4 : undefined, sort: sort === 'nearest' && !pos && !userPos ? 'best' : sort, lat: pos?.lat ?? userPos?.lat, lng: pos?.lng ?? userPos?.lng, page, size: 20,
    }).then((r) => { if (live) setRows(r); }).catch(() => { if (live) setErr('load'); });
    return () => { live = false; };
  }, [cat, serviceId, q, city?.id, f, sort, page, userPos?.lat, userPos?.lng, pos?.lat, pos?.lng, outside, retry]);
  const chip = (k, label) => <button type="button" aria-pressed={f[k]} className={`chip ${f[k] ? 'on' : ''}`} onClick={() => setF({ ...f, [k]: !f[k] })}>{label}</button>;
  return (
    <div className="browse">
      <div className="chip-row scroll">
        <button className={`chip ${!cat ? 'on' : ''}`} onClick={() => go('/browse')}>{t('All', 'सभी')}</button>
        {cats.map((c) => <button key={c.slug} className={`chip ${cat === c.slug ? 'on' : ''}`} onClick={() => go(`/browse?cat=${c.slug}`)}><CategoryIcon slug={c.slug} name={c.name} size={15} />{loc(t, c)}</button>)}
      </div>
      {serviceCatalog?.cat === cat && serviceCatalog.services.length > 0 && <label className="browse-service">
        {t('Compare a service', 'सर्विस की कीमतें देखें')}
        <select value={serviceId ?? ''} onChange={(event) => {
          const params = new URLSearchParams(query);
          if (event.target.value) params.set('service', event.target.value); else params.delete('service');
          go(`/browse?${params}`);
        }}>
          <option value="">{t('All services', 'सभी सर्विस')}</option>
          {serviceCatalog.services.map((service) => <option key={service.id} value={service.id}>{loc(t, service)}</option>)}
        </select>
      </label>}
      <div className="filter-bar">
        <div className="chip-row">{chip('available', <><Zap size={15} aria-hidden="true" />{t('Available now', 'अभी उपलब्ध')}</>)}{chip('verified', <><BadgeCheck size={15} aria-hidden="true" />{t('Verified', 'वेरिफाइड')}</>)}{chip('rating', <><Star size={15} aria-hidden="true" />4.0+</>)}{chip('experience', t('5+ years', '5+ साल'))}{chip('emergency', <><Siren size={15} aria-hidden="true" />{t('Emergency', 'इमरजेंसी')}</>)}</div>
        <select value={sort} onChange={(e) => setSort(e.target.value)} aria-label={t('Sort', 'क्रम चुनें')}>
          <option value="best">{t('Best match', 'बेस्ट मैच')}</option><option value="fastest">{t('Fastest', 'सबसे तेज़')}</option><option value="rating">{t('Top rated', 'टॉप रेटेड')}</option>
          <option value="price">{t('Price: low to high', 'कीमत: कम से ज़्यादा')}</option><option value="experience">{t('Most experienced', 'सबसे अनुभवी')}</option>{(pos || userPos) && <option value="nearest">{t('Nearest', 'सबसे पास')}</option>}
        </select>
      </div>
      {q && <p className="muted">{t('Results for', 'परिणाम:')} “{q}” <button className="link" onClick={() => go(cat ? `/browse?cat=${cat}` : '/browse')}>{t('clear', 'हटाएँ')}</button></p>}
      {err && <div role="alert"><p className="error">{t('Dialoo Partners could not be loaded.', 'Dialoo पार्टनर लोड नहीं हो सके।')}</p>
        <button type="button" className="btn outline sm" onClick={() => setRetry((value) => value + 1)}>{t('Retry', 'फिर कोशिश करें')}</button>
      </div>}
      <ServiceabilityNotice category={!!cat} status={cat && catSvc ? catSvc.status : undefined} />
      {err ? null : !rows ? <Spinner /> : outside ? null : rows.length === 0 ? (
        <Empty icon={<SearchX size={26} aria-hidden="true" />} title={t('No Dialoo Partners found', 'कोई Dialoo पार्टनर नहीं मिला')} text={t('Try removing a filter or searching a nearby category.', 'कोई फ़िल्टर हटाएँ या पास की श्रेणी खोजें।')} />
      ) : (
        <>
          {serviceId ? <CompareList rows={rows} onBook={(partner) => onBook(partner, serviceId)} />
            : <div className="grid">{rows.map((p) => <ProviderCard key={p.id} p={p} fav={favs.includes(p.id)} onFav={onFav} onBook={(partner) => onBook(partner, serviceId)} />)}</div>}
          <div className="pager">
            <button className="btn ghost" disabled={page === 0} onClick={() => setPage(page - 1)}><ChevronLeft size={16} aria-hidden="true" />{t('Previous', 'पिछला')}</button>
            <button className="btn ghost" disabled={rows.length < 20} onClick={() => setPage(page + 1)}>{t('Next', 'अगला')}<ChevronRight size={16} aria-hidden="true" /></button>
          </div>
        </>
      )}
    </div>
  );
}

/** Partners who offer the selected service, side by side: their own price and pricing model, charges, distance, arrival and experience. */
export function CompareList({ rows, onBook }) {
  const t = useT();
  return <div className="compare" aria-label={t('Compare Dialoo Partners', 'Dialoo पार्टनर की तुलना')}>
    {rows.map((p) => {
      const visit = Number(p.selected_visit_charge || 0) + Number(p.selected_travel_charge || 0);
      const model = MODEL_LABELS[p.selected_pricing_model];
      const inspection = p.selected_pricing_model === 'INSPECTION' || p.selected_pricing_model === 'CUSTOM_QUOTE';
      const experience = p.selected_experience_years ?? p.years_experience;
      return <article key={p.id} className="compare-row">
        <ProviderAvatar p={p} />
        <div>
          <b>{p.business_name}</b>{p.verified ? <BadgeCheck size={15} className="tick" aria-label={t('Verified', 'सत्यापित')} role="img" /> : null}
          <div className="meta">
            <span><Star size={12} fill="currentColor" aria-hidden="true" /> {Number(p.average_rating || 0).toFixed(1)} ({p.review_count || 0})</span>
            {p.distance_km != null && <span><MapPin size={12} aria-hidden="true" /> {p.distance_km} km</span>}
            {p.eta_minutes != null && <span><Clock size={12} aria-hidden="true" /> ~{p.eta_minutes} {t('min', 'मिनट')}</span>}
            {experience ? <span>{experience} {t('yrs experience', 'साल अनुभव')}</span> : null}
            <span className={p.available_now ? 'live-dot' : 'off-dot'}>{p.available_now ? t('Available now', 'अभी उपलब्ध') : t('Busy', 'व्यस्त')}</span>
          </div>
        </div>
        <div className="cost">
          <div>
            <b>{inspection && Number(p.selected_service_price) === 0 ? t('Quote after visit', 'विज़िट के बाद कीमत') : <>{p.selected_pricing_model === 'STARTING_FROM' ? `${t('from', 'से')} ` : ''}{money(p.selected_service_price)} {rateLabel(p, t)}</>}</b>
            {model && <small>{t(...model)}{p.selected_materials_included ? ` · ${t('materials included', 'सामान शामिल')}` : ''}</small>}
            <small>{visit > 0 ? `+ ${money(visit)} ${t('visit charge', 'विज़िट शुल्क')}` : t('No visit charge', 'कोई विज़िट शुल्क नहीं')}</small>
          </div>
          <span className="row gap">
            <button type="button" className="btn ghost sm" onClick={() => go(`/provider/${p.id}`)}>{t('Profile', 'प्रोफ़ाइल')}</button>
            <button type="button" className="btn primary sm" onClick={() => onBook(p)}>{t('Book', 'बुक करें')}</button>
          </span>
        </div>
      </article>;
    })}
  </div>;
}
