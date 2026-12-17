import React, { useEffect, useRef, useState } from 'react';
import { BadgeCheck, Bell as BellIcon, Clock, Heart, MapPin, Search, UserRound, X } from 'lucide-react';
import { catalogApi, customerApi, getSessionVersion, notificationApi } from './api.js';
import { scopedRead } from './scopedRead.js';
import { go } from './router.js';
import { CategoryIcon, NotificationIcon } from './icons.jsx';
import { Stars, loc, money, timeAgo, useT, useToast, usePolling, rateLabel } from './ui.jsx';

/** Provider photo when the API supplies one, otherwise a soft-blue initials tile. */
export function ProviderAvatar({ p, className = '', size, fallback }) {
  const [failedSources, setFailedSources] = useState([]);
  const index = Number(p.avatar_index);
  const builtIn = Number.isInteger(index) && index >= 1 && index <= 7 ? `/partner-avatars/${index}.webp` : null;
  const src = [p.photo_url, p.avatar_url, builtIn].find((url) => url && !failedSources.includes(url));
  const initials = (p.business_name || '').trim().split(/\s+/).slice(0, 2).map((w) => w[0]).join('').toUpperCase();
  return (
    <span className={`pavatar ${className}`} style={size ? { width: size, height: size, display: 'inline-grid', verticalAlign: 'middle' } : undefined} aria-hidden="true">
      {src ? <img src={src} alt="" loading="lazy" referrerPolicy="no-referrer" onError={() => setFailedSources((previous) => [...previous.slice(-3), src])} /> : (fallback ?? (initials || <UserRound size={size ? size * 0.55 : 24} />))}
    </span>
  );
}

/**
 * One provider card for every list (Available Right Now, Top Rated, Trusted Professionals, Browse, Favourites).
 * Hierarchy: name -> service details -> trust signals -> price -> Book.
 */
export function ProviderCard({ p, fav, onFav, onBook, compact, bookLabel }) {
  const t = useT();
  const open = () => go(`/provider/${p.id}`);
  const label = bookLabel || (compact ? t('Book', 'बुक करें') : t('Book Now', 'अभी बुक करें'));
  return (
    <article className={`pcard ${compact ? 'compact' : ''}`} tabIndex={0} onClick={open}
      onKeyDown={(e) => { if (e.target === e.currentTarget && (e.key === 'Enter' || e.key === ' ')) { e.preventDefault(); open(); } }}>
      <div className="pcard-top">
        <ProviderAvatar p={p} />
        <div className="pcard-main">
          <h3>
            <span className="name">{p.business_name}</span>
            {p.verified ? <span className="tick" title={t('Verified', 'वेरिफाइड')}><BadgeCheck size={17} role="img" aria-label={t('Verified', 'वेरिफाइड')} /></span> : null}
          </h3>
          <p className="pcard-sub">
            <span>{loc(t, p, 'category')}</span>
            <span>{p.years_experience || 0} {t('yrs exp', 'साल अनुभव')}</span>
            {p.distance_km != null && <span className="dist"><MapPin size={12} aria-hidden="true" />{p.distance_km} km</span>}
          </p>
        </div>
        {onFav && (
          <button className={`heart ${fav ? 'on' : ''}`} aria-label={fav ? t('Remove from favourites', 'पसंदीदा से हटाएँ') : t('Add to favourites', 'पसंदीदा में जोड़ें')} aria-pressed={!!fav}
            onClick={(e) => { e.stopPropagation(); onFav(p.id); }}><Heart size={19} aria-hidden="true" /></button>
        )}
      </div>
      <div className="pcard-meta">
        <Stars value={p.average_rating} /><span className="muted">({p.review_count})</span>
        {p.available_now ? <span className="live-dot">{t('Available now', 'अभी उपलब्ध')}</span> : <span className="off-dot">{t('Busy', 'व्यस्त')}</span>}
      </div>
      {!compact && <p className="pcard-desc">{p.description}</p>}
      <div className="pcard-foot">
        <div>
          <div className="price"><b>{money(p.selected_service_price ?? p.price_from)}</b><span className="muted"> {p.selected_service_price == null ? t('onwards', 'से शुरू') : rateLabel(p, t) || t('for selected service', 'चुनी गई सर्विस की कीमत')}</span></div>
          <div className="eta"><Clock size={13} aria-hidden="true" />~{p.eta_minutes || 45} {t('min', 'मिनट')}</div>
        </div>
        <button className="btn primary sm" onClick={(e) => { e.stopPropagation(); onBook(p); }}>{label}</button>
      </div>
    </article>
  );
}

/** Search box with live suggestions for services, categories and providers. */
export function SearchBox({ value, onChange, onSubmit }) {
  const t = useT();
  const [open, setOpen] = useState(false); const [sg, setSg] = useState(null); const timer = useRef();
  useEffect(() => {
    clearTimeout(timer.current);
    if ((value || '').trim().length < 2) { setSg(null); return undefined; }
    timer.current = setTimeout(() => catalogApi.suggest(value.trim()).then(setSg).catch(() => setSg(null)), 220);
    return () => clearTimeout(timer.current);
  }, [value]);
  const none = sg && !sg.categories.length && !sg.services.length && !sg.providers.length;
  return (
    <div className="searchbox">
      <Search className="s-ico" size={18} aria-hidden="true" />
      <input value={value} onChange={(e) => { onChange(e.target.value); setOpen(true); }} onFocus={() => setOpen(true)} onBlur={() => setTimeout(() => setOpen(false), 160)}
        onKeyDown={(e) => { if (e.key === 'Enter') { setOpen(false); onSubmit(value); } }}
        placeholder={t('Search for electrician, plumber, car repair...', 'इलेक्ट्रीशियन, प्लंबर, कार रिपेयर खोजें...')} aria-label={t('Search services', 'सर्विस खोजें')} />
      {value && <button className="clear" aria-label={t('Clear search', 'खोज हटाएँ')} onMouseDown={(e) => { e.preventDefault(); onChange(''); }}><X size={16} aria-hidden="true" /></button>}
      {open && sg && (
        <div className="suggest">
          {sg.categories.map((c) => <button key={c.slug} onMouseDown={() => go(`/browse?cat=${c.slug}`)}><CategoryIcon slug={c.slug} name={c.name} size={18} />{loc(t, c)}<em>{t('Category', 'श्रेणी')}</em></button>)}
          {sg.services.map((s) => <button key={s.name} onMouseDown={() => go(`/browse?cat=${s.category_slug}&q=${encodeURIComponent(s.name)}`)}><CategoryIcon slug={s.category_slug} name={s.name} size={18} />{loc(t, s)}<em>{money(s.base_price)}</em></button>)}
          {sg.providers.map((p) => <button key={p.id} onMouseDown={() => go(`/provider/${p.id}`)}><ProviderAvatar p={p} size={26} />{p.business_name}<em>{p.category}</em></button>)}
          {none && <div className="muted pad">{t('No match. Try another word.', 'कुछ नहीं मिला। दूसरा शब्द आज़माएँ।')}</div>}
        </div>
      )}
    </div>
  );
}

/** Notification bell: polls every 12s, shows a toast when something new arrives. */
export function Bell({ api = notificationApi, signedIn, onOpen }) {
  const t = useT();
  const toast = useToast(); const [n, setN] = useState(0); const last = useRef(null);
  usePolling(async () => {
    const session = getSessionVersion();
    const r = await api.unread();
    if (session !== getSessionVersion()) return;
    setN(r.unread);
    if (last.current !== null && r.latestId > last.current) {
      const list = await (api.notifications ? api.notifications(0) : api.list(0, 3));
      if (session !== getSessionVersion()) return;
      const fresh = (list.items || []).filter((x) => x.id > last.current && !x.read_at).slice(0, 2);
      fresh.forEach((x) => toast(`${x.title}: ${x.body}`.slice(0, 140), 'info'));
    }
    last.current = r.latestId;
  }, 12000, [signedIn], signedIn);
  return (
    <button className="icon-btn bell" aria-label={t(`Notifications (${n} unread)`, `सूचनाएँ (${n} अपठित)`)} onClick={onOpen}>
      <BellIcon size={20} aria-hidden="true" />{n > 0 && <b className="count">{n > 9 ? '9+' : n}</b>}
    </button>
  );
}

export function NotificationList({ api = notificationApi, onNavigate }) {
  const t = useT(); const [items, setItems] = useState(null); const [err, setErr] = useState('');
  const read = useRef(null);
  const load = () => read.current?.run();
  useEffect(() => {
    const session = getSessionVersion();
    const scope = scopedRead(() => api.notifications ? api.notifications(0) : api.list(0, 40), {
      current: () => session === getSessionVersion(),
      apply: (result) => { setItems(result.items || []); setErr(''); },
      fail: () => setErr(t('Notifications could not be loaded.', 'सूचनाएँ लोड नहीं हो सकीं।')),
    });
    read.current = scope;
    return () => { scope.close(); read.current = null; };
  }, [api, t]);
  usePolling(load, 15000);
  const readAll = async () => { await (api.readAll || notificationApi.readAll)(); load(); };
  const open = async (n) => {
    const scope = read.current;
    if (!scope?.active()) return;
    if (!n.read_at) { try { await (api.readOne ? api.readOne(n.id) : notificationApi.read(n.id)); } catch { /* ignore */ } }
    if (!scope.active()) return;
    if (onNavigate) onNavigate(n); else if (n.entity_type === 'BOOKING') go(`/booking/${n.entity_id}`);
    load();
  };
  if (err) return <div role="alert"><p className="error">{err}</p><button type="button" className="btn outline sm" onClick={load}>{t('Retry', 'फिर कोशिश करें')}</button></div>;
  if (!items) return <p className="muted pad">{t('Loading…', 'लोड हो रहा है…')}</p>;
  return (
    <div className="notif-list">
      <div className="row between"><b>{items.filter((x) => !x.read_at).length} {t('unread', 'अपठित')}</b><button className="link" onClick={readAll}>{t('Mark all read', 'सब पढ़ा हुआ करें')}</button></div>
      {!items.length && <p className="muted pad">{t('No notifications yet. Booking updates will appear here.', 'अभी कोई सूचना नहीं। बुकिंग अपडेट यहाँ दिखेंगे।')}</p>}
      {items.map((n) => (
        <button key={n.id} className={`notif ${n.read_at ? '' : 'unread'} p-${n.priority}`} onClick={() => open(n)}>
          <span className="n-ico">{n.partner_id != null
            ? <ProviderAvatar p={n} size={36} fallback={iconFor(n.type)} /> : iconFor(n.type)}</span>
          <span className="n-body"><b>{n.title}</b><span>{n.body}</span><em>{timeAgo(n.created_at)}</em></span>
          {!n.read_at && <i className="dot" />}
        </button>
      ))}
    </div>
  );
}
export function iconFor(type = '') { return <NotificationIcon type={type} size={20} />; }

export function useFavourites(signedIn) {
  const [ids, setIds] = useState([]);
  const pending = useRef(new Set());
  const toast = useToast();
  const t = useT();
  const active = useRef(false);
  useEffect(() => {
    let current = true;
    active.current = signedIn;
    if (signedIn) customerApi.favourites().then((items) => {
      if (current) setIds(items);
    }).catch(() => {});
    else setIds([]);
    return () => { current = false; active.current = false; };
  }, [signedIn]);
  const toggle = async (id) => {
    if (!active.current || pending.current.has(id)) return;
    pending.current.add(id);
    try {
      const remove = ids.includes(id);
      if (remove) await customerApi.removeFav(id);
      else await customerApi.addFav(id);
      if (!active.current) return;
      setIds((previous) => remove ? previous.filter((item) => item !== id) : [id, ...previous.filter((item) => item !== id)]);
      if (!remove) toast(t('Added to favourites', 'पसंदीदा में जोड़ा गया'), 'ok');
    } catch {
      if (active.current) toast(t('Could not update favourites. Try again.', 'पसंदीदा सूची नहीं बदली जा सकी। फिर कोशिश करें।'), 'err');
    } finally {
      pending.current.delete(id);
    }
  };
  return [ids, toggle];
}
