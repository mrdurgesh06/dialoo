import { WeeklySchedule } from '../../shared/WeeklySchedule.jsx';
import { CustomerPortfolio } from '../partner/PartnerPortfolio.jsx';
import { AssetGallery } from '../../shared/FeatureMedia.jsx';
import React, { useEffect, useState } from 'react';
import { catalogApi } from '../../shared/api.js';
import { back } from '../../shared/router.js';
import { Spinner, Stars, dateTime, loc, money, useT, rateLabel } from '../../shared/ui.jsx';
import { ArrowLeft, BadgeCheck, CornerDownRight, Heart } from 'lucide-react';
import { ProviderAvatar } from '../../shared/parts.jsx';
import { MODEL_LABELS } from '../partner/onboardingRules.js';

export default function ProviderPage({ id, fav, onFav, onBook }) {
  const t = useT(); const [p, setP] = useState(null); const [err, setErr] = useState('');
  const [revision, refresh] = useState(0);
  useEffect(() => {
    let active = true;
    setErr('');
    catalogApi.provider(id).then((row) => { if (active) setP(row); })
      .catch((error) => { if (active) setErr(error.message); });
    return () => { active = false; };
  }, [id, revision]);
  if (err) return <div><button className="link" onClick={back}><ArrowLeft size={16} aria-hidden="true" />{t('Back', 'वापस')}</button><p className="error">{err}</p></div>;
  if (!p || String(p.id) !== String(id)) return <Spinner />;
  return (
    <div className="ppage">
      <button className="link" onClick={back}><ArrowLeft size={16} aria-hidden="true" />{t('Back', 'वापस')}</button>
      <section className="ph-card">
        <ProviderAvatar p={p} className="xl" />
        <div className="ph-main">
          <h1>{p.business_name}{p.verified ? <span className="tick"><BadgeCheck size={22} aria-hidden="true" role="img" aria-label={t('Verified', 'सत्यापित')} /></span> : null}</h1>
          <p className="muted">{loc(t, p, 'category')} · {p.address}</p>
          <div className="pcard-meta"><Stars value={p.average_rating} /><span className="muted">{p.review_count} {t('reviews', 'रिव्यू')}</span>{p.available_now ? <span className="live-dot">{t('Available now', 'अभी उपलब्ध')}</span> : <span className="off-dot">{t('Busy', 'व्यस्त')}</span>}</div>
          <p className="muted small">Dialoo ID: {p.public_id}</p>
        </div>
        <button className={`heart lg ${fav ? 'on' : ''}`} onClick={() => onFav(p.id)} aria-label={t('Favourite', 'पसंदीदा')} aria-pressed={!!fav}><Heart size={26} aria-hidden="true" /></button>
      </section>
      <div className="stat-row">
        <div><b>{p.completed_jobs_count}</b><span>{t('Jobs done', 'काम पूरे')}</span></div>
        <div><b>{p.years_experience || 0}+</b><span>{t('Years', 'साल')}</span></div>
        <div><b>~{p.avg_response_minutes}m</b><span>{t('Response', 'जवाब')}</span></div>
        <div><b>{p.eta_minutes}m</b><span>{t('Arrives in', 'पहुँचेगा')}</span></div>
      </div>
      {p.description && <section className="card"><h3>{t('About', 'परिचय')}</h3><p>{p.description}</p><p className="muted small">{t('Languages', 'भाषाएँ')}: {p.languages}</p></section>}
      <section className="card">
        <h3>{t('Services & prices', 'सर्विस और कीमत')}</h3>
        {p.services.length === 0 ? <p className="muted">{t('Starting price', 'शुरुआती कीमत')}: {money(p.price_from)}</p> : p.services.map((s) => (
          <div className="svc-row" key={s.id}><div><b>{loc(t, s)}</b><span className="muted"> · ~{s.duration_minutes} {t('min', 'मिनट')}{MODEL_LABELS[s.pricing_model] ? ` · ${t(...MODEL_LABELS[s.pricing_model])}` : ''}{Number(s.visit_charge) > 0 ? ` · + ${money(s.visit_charge)} ${t('visit', 'विज़िट')}` : ''}{s.materials_included ? ` · ${t('materials included', 'सामान शामिल')}` : ''}</span>{s.notes && <small className="muted" style={{ display: 'block' }}>{s.notes}</small>}</div><div className="row"><b>{s.pricing_model === 'STARTING_FROM' ? `${t('from', 'से')} ` : ''}{money(s.price)} {rateLabel(s, t)}</b><button className="btn outline sm" onClick={() => onBook(p, s.id)}>{t('Add', 'जोड़ें')}</button></div></div>
        ))}
      </section>
      <WeeklySchedule providerId={id} />
      <CustomerPortfolio providerId={id} onBook={() => onBook(p)} />
      <section className="card">
        <h3>{t('Consumer reviews', 'कंज़्यूमर रिव्यू')}</h3>
        {!!p.rating_distribution?.length && <div className="row wrap gap">
          {p.rating_distribution.map((row) => <span key={row.rating}>{row.rating} ★ · {row.total}</span>)}
        </div>}
        {p.reviews.length === 0 ? <p className="muted">{t('No reviews yet.', 'अभी कोई रिव्यू नहीं।')}</p> : p.reviews.map((r, i) => (
          <div className="review" key={i}><div className="row between"><b>{t('Verified customer', 'सत्यापित ग्राहक')}</b><Stars value={r.rating} /></div><p>{r.comment || '—'}</p><AssetGallery assets={r.media} onRefresh={() => refresh((value) => value + 1)} />{r.provider_response && <p className="reply"><CornerDownRight size={14} aria-hidden="true" /> {r.provider_response}</p>}<span className="muted small">{dateTime(r.created_at)}</span></div>
        ))}
      </section>
      <div className="sticky-cta"><div><b>{money(p.price_from)}</b><span className="muted"> {t('onwards', 'से शुरू')}</span></div><button className="btn primary" onClick={() => onBook(p)}>{t('Book now', 'अभी बुक करें')}</button></div>
    </div>
  );
}
