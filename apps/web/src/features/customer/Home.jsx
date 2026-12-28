import React, { useContext, useEffect, useRef, useState } from 'react';
import { ArrowRight, BadgeCheck, Check, ChevronLeft, ChevronRight, ChevronUp, Clock, Copy, Droplets, Heart, LayoutGrid, Megaphone, SearchX, ShieldCheck, Siren, Star, TicketPercent, Zap } from 'lucide-react';
import { api, catalogApi, customerApi } from '../../shared/api.js';
import { collectPublicArtwork, readPublicBanners, writePublicBanners } from '../../shared/publicBannerCache.js';
import { go } from '../../shared/router.js';
import { CategoryIcon, ServiceIcon } from '../../shared/icons.jsx';
import { Empty, LangContext, Spinner, loc, useT, useToast } from '../../shared/ui.jsx';
import { ProviderCard } from '../../shared/parts.jsx';
import { useLocation } from '../../shared/location/locationContext.js';
import { ServiceabilityNotice } from '../../shared/location/LocationSelector.jsx';
import './home.css';

/** Horizontal carousel: swipe on touch, arrow buttons on desktop (shown only when there is more to scroll). No visible scrollbar. */
function Rail({ children, className = 'rail', railRef, label }) {
  const t = useT(); const own = useRef(null); const ref = railRef || own;
  const [edges, setEdges] = useState({ prev: false, next: false });
  useEffect(() => {
    const el = ref.current; if (!el) return undefined;
    const update = () => {
      const prev = el.scrollLeft > 4; const next = el.scrollLeft + el.clientWidth < el.scrollWidth - 4;
      setEdges((e) => (e.prev === prev && e.next === next ? e : { prev, next }));
    };
    update();
    el.addEventListener('scroll', update, { passive: true });
    const observer = typeof ResizeObserver === 'function' ? new ResizeObserver(update) : null;
    observer?.observe(el); window.addEventListener('resize', update);
    return () => { el.removeEventListener('scroll', update); observer?.disconnect(); window.removeEventListener('resize', update); };
  }, [ref, children]);
  const scroll = (dir) => { const el = ref.current; if (el) el.scrollBy({ left: dir * el.clientWidth * 0.8, behavior: 'smooth' }); };
  return (
    <div className="rail-wrap">
      {edges.prev && <button className="rail-btn prev" aria-label={t('Scroll left', 'बाएँ स्क्रॉल करें')} onClick={() => scroll(-1)}><ChevronLeft size={18} aria-hidden="true" /></button>}
      <div className={className} ref={ref} aria-label={label}>{children}</div>
      {edges.next && <button className="rail-btn next" aria-label={t('Scroll right', 'दाएँ स्क्रॉल करें')} onClick={() => scroll(1)}><ChevronRight size={18} aria-hidden="true" /></button>}
    </div>
  );
}

export default function Home({ city, user, favs, onFav, onBook, flags, userPos }) {
  const t = useT(); const { lang: language } = useContext(LangContext); const toast = useToast(); const { outside } = useLocation();
  const [cats, setCats] = useState(null); const [banners, setBanners] = useState([]); const [coupons, setCoupons] = useState([]);
  const [now, setNow] = useState(null); const [top, setTop] = useState(null); const [again, setAgain] = useState(null);
  const bannerRail = useRef(null); const [allCats, setAllCats] = useState(false);
  const [copied, setCopied] = useState(null);
  const [tab, setTab] = useState('recent'); const [favCache, setFavCache] = useState({});

  useEffect(() => { catalogApi.categories().then(setCats).catch(() => setCats([])); catalogApi.coupons().then(setCoupons).catch(() => {}); }, []);
  useEffect(() => {
    let active = true;
    setBanners(readPublicBanners(localStorage, language));
    let revision = 0;
    const refreshBanners = () => {
      const request = ++revision;
      return catalogApi.banners()
      .then(async (items) => {
        if (!active || request !== revision) return;
        setBanners(items);
        const previous = readPublicBanners(localStorage, language);
        writePublicBanners(localStorage, language, items);
        const prepared = await collectPublicArtwork(items, previous, (id, variant) =>
          api(`/banners/${id}/public-artwork/${variant}?platform=WEB`, { auth: false, cache: false }));
        if (active && request === revision) writePublicBanners(localStorage, language, prepared);
      })
      .catch(() => { if (active && request === revision) setBanners(readPublicBanners(localStorage, language)); });
    };
    refreshBanners();
    const refreshVisible = () => { if (!document.hidden) refreshBanners(); };
    const timer = setInterval(refreshVisible, 180_000);
    return () => { active = false; clearInterval(timer); };
  }, [language]);

  // Nearby partners follow the SELECTED service location. `live` drops the answer of an earlier location so it can never replace the current one,
  // and nothing is requested (or faked) for a place Dialoo does not cover.
  useEffect(() => {
    if (outside) { setNow([]); setTop([]); return undefined; }
    let live = true;
    const base = { ...(city ? { cityId: city.id } : {}), ...(userPos ? { lat: userPos.lat, lng: userPos.lng } : {}) };
    catalogApi.providers({ ...base, available: true, sort: userPos ? 'nearest' : 'fastest', size: 10 }).then((r) => { if (live) setNow(r); }).catch(() => { if (live) setNow([]); });
    catalogApi.providers({ ...base, sort: 'rating', size: 10 }).then((r) => { if (live) setTop(r); }).catch(() => { if (live) setTop([]); });
    return () => { live = false; };
  }, [city?.id, userPos?.lat, userPos?.lng, outside]); // eslint-disable-line
  useEffect(() => {
    setAgain(null);
    if (!user) return undefined;
    let live = true;
    customerApi.bookings().then(async (bs) => {
      if (!live) return;
      const ids = [...new Set(bs.filter((b) => b.status === 'COMPLETED').map((b) => b.provider_id))].slice(0, 6);
      const rows = await catalogApi.providerSummaries(ids);
      if (live) setAgain(ids.map((id) => rows.find((row) => String(row.id) === String(id))).filter(Boolean));
    }).catch(() => { if (live) setAgain([]); });
    return () => { live = false; };
  }, [user]);

  // favourite providers are only fetched when that tab is opened, and each provider is fetched once
  const favIds = favs.slice(0, 6);
  useEffect(() => {
    if (!user || tab !== 'fav') return undefined;
    const missing = favIds.filter((id) => !(id in favCache));
    if (!missing.length) return undefined;
    let live = true;
    catalogApi.providerSummaries(missing)
      .then((rows) => { if (live) setFavCache((c) => ({ ...c, ...Object.fromEntries(missing.map((id) => [id, rows.find((row) => String(row.id) === String(id)) || null])) })); })
      .catch(() => { if (live) setFavCache((c) => ({ ...c, ...Object.fromEntries(missing.map((id) => [id, null])) })); });
    return () => { live = false; };
  }, [user, tab, favIds.join(',')]); // eslint-disable-line
  const favRows = favIds.map((id) => favCache[id]).filter(Boolean);
  const favLoading = favIds.some((id) => !(id in favCache));

  useEffect(() => {
    const rail = bannerRail.current;
    if (!rail || banners.length < 2 || window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
      return undefined;
    }
    const id = setInterval(() => {
      if (document.hidden || rail.matches(':hover, :focus-within')) return;
      const next = [...rail.children].find((slide) => slide.offsetLeft > rail.scrollLeft + 2);
      rail.scrollTo({ left: next?.offsetLeft ?? 0, behavior: 'smooth' });
    }, 4500);
    return () => clearInterval(id);
  }, [banners]);

  const copy = (code) => {
    navigator.clipboard?.writeText(code).catch(() => {});
    setCopied(code); setTimeout(() => setCopied((c) => (c === code ? null : c)), 2000);
    toast(`${code} ${t('copied — use it at checkout', 'कॉपी हुआ — चेकआउट पर लगाएँ')}`, 'ok');
  };
  const bannerClick = (banner) => {
    const action = banner.presentation?.action || 'LEGACY';
    const target = banner.presentation?.target;
    switch (action) {
      case 'NONE': return;
      case 'SERVICE': return go(`/browse?q=${encodeURIComponent(target)}`);
      case 'CATEGORY': return go(`/browse?cat=${encodeURIComponent(target)}`);
      case 'COUPON': return copy(target);
      case 'OFFER': return document.getElementById('home-offers')?.scrollIntoView({ block: 'start' });
      case 'EXTERNAL': {
        try {
          const url = new URL(target);
          if (url.protocol === 'https:' && url.hostname && !url.username && !url.password && !url.port) {
            window.open(url.href, '_blank', 'noopener,noreferrer');
          }
        } catch { /* Invalid targets from an older backend are ignored. */ }
        return;
      }
      default:
        if (banner.coupon_code) copy(banner.coupon_code);
        if (banner.target_category_slug) return go(`/browse?cat=${encodeURIComponent(banner.target_category_slug)}`);
        if (!banner.coupon_code) go('/browse');
    }
  };
  // conditions come straight from the coupon API fields (nothing is invented)
  const couponTerms = (c) => [
    Number(c.min_order) > 0 && `${t('Min order', 'न्यूनतम ऑर्डर')} ₹${Number(c.min_order)}`,
    c.discount_type === 'PERCENT' && Number(c.max_discount) > 0 && `${t('Up to', 'अधिकतम')} ₹${Number(c.max_discount)}`,
    c.first_booking_only && t('First booking only', 'सिर्फ़ पहली बुकिंग'),
  ].filter(Boolean).join(' · ');
  const promoIcon = (b) => (b.target_category_slug ? <CategoryIcon slug={b.target_category_slug} size={22} /> : b.coupon_code ? <TicketPercent size={22} aria-hidden="true" /> : <Megaphone size={22} aria-hidden="true" />);

  return (
    <div className="home">
      <ServiceabilityNotice />
      {banners.length > 0 && (
        <Rail className="quick-grid" railRef={bannerRail} label={t('Offers', 'ऑफ़र')}>
          {banners.map((banner) => {
            const settings = banner.presentation;
            const image = banner.desktop_image_url || banner.mobile_image_url || banner.offline_artwork;
            const title = t(banner.title, settings?.titleHi || banner.title);
            const subtitle = t(banner.subtitle, settings?.subtitleHi || banner.subtitle);
            const label = t(banner.cta_label, settings?.ctaHi || banner.cta_label);
            const imageOnly = settings?.mode === 'IMAGE_ONLY' && image;
            const Component = settings?.action === 'NONE' ? 'div' : 'button';
            return (
              <Component key={banner.id} className={`quick-card banner-card ${image ? 'with-artwork' : ''}`}
                aria-label={title} onClick={Component === 'button' ? () => bannerClick(banner) : undefined}
                style={{ backgroundColor: settings?.background, color: settings?.textColor }}>
                {image && <picture>
                  {banner.mobile_image_url && <source media="(max-width: 600px)" srcSet={banner.mobile_image_url} />}
                  <img src={image} alt="" loading="lazy" referrerPolicy="no-referrer" />
                </picture>}
                {!imageOnly && <span className="quick-copy banner-copy">
                  <b>{title}</b>
                  {subtitle && <em>{subtitle}</em>}
                  {label && <span className="banner-label" style={{ backgroundColor: settings?.buttonColor }}>{label}</span>}
                </span>}
                {!image && <span className="quick-ico">{promoIcon(banner)}</span>}
              </Component>
            );
          })}
        </Rail>
      )}

      {/* D. services */}
      <section>
        <div className="sec-head"><h2><span className="sec-bar" aria-hidden="true" />{t('Services in Minutes', 'मिनटों में सर्विस')}</h2><button className="link see-all" onClick={() => go('/browse')}>{t('See all', 'सब देखें')}<ArrowRight size={15} aria-hidden="true" /></button></div>
        {!cats ? <Spinner /> : (
          <div className="cat-grid">
            {(allCats ? cats : cats.slice(0, 11)).map((c) => (
              <button key={c.slug} className="cat" onClick={() => go(`/browse?cat=${c.slug}`)}>
                <span className="cat-ico"><ServiceIcon slug={c.slug} name={c.name} /></span><b>{loc(t, c)}</b><em><Clock size={11} aria-hidden="true" />~{c.eta_minutes} {t('min', 'मिनट')}</em>
              </button>
            ))}
            {cats.length > 11 && (
              <button className="cat more" onClick={() => setAllCats(!allCats)}>
                <span className="cat-ico">{allCats ? <ChevronUp size={26} aria-hidden="true" /> : <LayoutGrid size={26} strokeWidth={1.9} aria-hidden="true" />}</span>
                <b>{allCats ? t('Show less', 'कम दिखाएँ') : `${t('All Services', 'सभी सर्विस')} (${cats.length})`}</b>
              </button>
            )}
          </div>
        )}
      </section>

      {/* E. emergency (honours the EMERGENCY_ENABLED feature flag) */}
      {flags?.EMERGENCY_ENABLED !== false && (
        <button className="emergency-strip" onClick={() => go('/emergency')}>
          <span className="em-ico"><Siren size={24} aria-hidden="true" /></span>
          <span className="em-copy"><b>{t('Emergency Help', 'इमरजेंसी मदद')}</b><em>{t('Vehicle breakdown, electrical, water leakage — get help fast.', 'गाड़ी खराब, बिजली, पानी लीकेज — तुरंत मदद।')}</em></span>
          <span className="em-go" aria-hidden="true"><ArrowRight size={18} /></span>
        </button>
      )}

      {/* F. offers */}
      {coupons.length > 0 && (
        <section id="home-offers">
          <div className="sec-head"><h2><TicketPercent className="sec-ico" size={20} aria-hidden="true" />{t('Offers for You', 'आपके लिए ऑफर')}</h2></div>
          <Rail>
            {coupons.map((c) => (
              <button key={c.code} className={`offer ${copied === c.code ? 'copied' : ''}`} onClick={() => copy(c.code)} aria-label={`${t('Copy code', 'कोड कॉपी करें')} ${c.code}`}>
                <span className="off-pct">{c.discount_type === 'PERCENT' ? `${Number(c.discount_value)}%` : `₹${Number(c.discount_value)}`}<small>{t('OFF', 'छूट')}</small></span>
                <span className="offer-body">
                  <b className="offer-code">{c.code}</b><em className="offer-desc">{c.description}</em>
                  {couponTerms(c) && <small className="offer-cond">{couponTerms(c)}</small>}
                </span>
                <span className="offer-copy" aria-hidden="true">{copied === c.code ? <Check size={18} /> : <Copy size={18} />}</span>
              </button>
            ))}
          </Rail>
        </section>
      )}

      {/* G. available right now */}
      <section>
        <div className="sec-head"><h2><Zap className="sec-ico orange" size={20} aria-hidden="true" />{t('Available Right Now', 'अभी उपलब्ध')}</h2><button className="link" onClick={() => go('/browse?available=1&sort=fastest')}>{t('See all', 'सब देखें')}</button></div>
        {!now ? <Spinner /> : now.length === 0 ? <Empty icon={<Clock size={26} aria-hidden="true" />} title={t('No one is online right now', 'अभी कोई ऑनलाइन नहीं')} text={t('Try browsing all Dialoo Partners and schedule for later.', 'सभी Dialoo पार्टनर देखें और बाद के लिए शेड्यूल करें।')} /> : (
          <Rail>{now.map((p) => <ProviderCard key={p.id} p={p} compact fav={favs.includes(p.id)} onFav={onFav} onBook={onBook} />)}</Rail>
        )}
      </section>

      {/* H. top rated */}
      <section>
        <div className="sec-head"><h2><Star className="sec-ico orange" size={20} fill="currentColor" aria-hidden="true" />{t('Top Rated Near You', 'आपके पास टॉप रेटेड')}</h2><button className="link" onClick={() => go('/browse?sort=rating')}>{t('See all', 'सब देखें')}</button></div>
        {!top ? <Spinner /> : top.length === 0 ? <Empty icon={<SearchX size={26} aria-hidden="true" />} title={t('No Dialoo Partners in this city yet', 'इस शहर में अभी कोई Dialoo पार्टनर नहीं')} text={t('We are adding professionals in your city. Please check back soon.', 'हम आपके शहर में प्रोफेशनल जोड़ रहे हैं। जल्दी फिर देखें।')} /> : (
          <div className="top-grid">{top.map((p) => <ProviderCard key={p.id} p={p} fav={favs.includes(p.id)} onFav={onFav} onBook={onBook} />)}</div>
        )}
      </section>

      {/* I. recent + favourite providers (signed-in customers only; real data, no placeholders) */}
      {user && (
        <section>
          <div className="sec-head"><h2><ShieldCheck className="sec-ico" size={20} aria-hidden="true" />{t('Your Trusted Professionals', 'आपके भरोसेमंद प्रोफेशनल')}</h2></div>
          <div className="seg" role="tablist">
            <button role="tab" aria-selected={tab === 'recent'} className={tab === 'recent' ? 'on' : ''} onClick={() => setTab('recent')}>{t('Recently booked', 'हाल में बुक किए')}</button>
            <button role="tab" aria-selected={tab === 'fav'} className={tab === 'fav' ? 'on' : ''} onClick={() => setTab('fav')}><Heart size={14} aria-hidden="true" />{t('Favourites', 'पसंदीदा')}</button>
          </div>
          {tab === 'recent' ? (
            again === null ? <Spinner /> : again.length === 0 ? (
              <Empty icon={<BadgeCheck size={26} aria-hidden="true" />} title={t('No bookings yet', 'अभी कोई बुकिंग नहीं')} text={t('Professionals you book will appear here for quick rebooking.', 'जिन प्रोफेशनल को आप बुक करेंगे वे यहाँ दिखेंगे।')} action={<button className="btn primary" onClick={() => go('/browse')}>{t('Explore services', 'सर्विस खोजें')}</button>} />
            ) : <Rail>{again.map((p) => <ProviderCard key={p.id} p={p} compact bookLabel={t('Book again', 'फिर से बुक करें')} fav={favs.includes(p.id)} onFav={onFav} onBook={onBook} />)}</Rail>
          ) : (
            favIds.length === 0 ? (
              <Empty icon={<Heart size={26} aria-hidden="true" />} title={t('No favourites yet', 'अभी कोई पसंदीदा नहीं')} text={t('Tap the heart on any Dialoo Partner to save them here.', 'किसी Dialoo पार्टनर पर दिल दबाएँ, वे यहाँ सेव होंगे।')} />
            ) : favLoading && favRows.length === 0 ? <Spinner /> : (
              <Rail>{favRows.map((p) => <ProviderCard key={p.id} p={p} compact fav onFav={onFav} onBook={onBook} />)}</Rail>
            )
          )}
        </section>
      )}

      <p className="trust-note muted">{t('Dialoo verification is a trust signal, not a guarantee of service quality.', 'Dialoo वेरिफिकेशन भरोसे का संकेत है, सेवा गुणवत्ता की गारंटी नहीं।')}</p>
    </div>
  );
}
