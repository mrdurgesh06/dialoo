import React, { useContext, useEffect, useMemo, useState } from 'react';
import { BellRing, ChevronRight, ClipboardList, Compass, Construction, FileText, Handshake, House, Languages, LogIn, LogOut, Siren, Tractor, UserRound } from 'lucide-react';
import LoginPage from '../auth/LoginPage.jsx';
import { authApi, catalogApi, customerApi, getToken, setSession } from '../../shared/api.js';
import { LocationProvider, useLocation } from '../../shared/location/LocationProvider.jsx';
import { LocationNotices, LocationSelector } from '../../shared/location/LocationSelector.jsx';
import { go, parseHash, useRoute } from '../../shared/router.js';
import { PUBLIC_DEEP_LINKS } from '../../shared/seoShell.js';
import { LangContext, OfflineBanner, RoleContext, Sheet, ToastHost, StatusBadge, useToast, usePolling } from '../../shared/ui.jsx';
import Browse from './Browse.jsx';
import Bookings, { ACTIVE } from './Bookings.jsx';
import Checkout from './Checkout.jsx';
import Home from './Home.jsx';
import { Bell, NotificationList, SearchBox, useFavourites } from '../../shared/parts.jsx';
import ProviderPage from '../provider/ProviderPage.jsx';
import TopNav from '../../shared/TopNav.jsx';

import TermsPage from '../legal/TermsPage.jsx';
import DeleteAccountPage from '../legal/DeleteAccountPage.jsx';
import { Emergency, Profile, Projects, Rentals } from './More.jsx';

import '../../styles/shell.css';

const PartnerShell = React.lazy(() => import('../partner/PartnerShell.jsx'));
const Tracking = React.lazy(() => import('./Tracking.jsx'));
function LoadingPage() { return <div className="splash" role="status"><img src="/dialoo-logo.jpeg" alt="Dialoo" /></div>; }

export default function CustomerApp() {
  const [lang, setLang] = useState(() => localStorage.getItem('dialoo-lang') || 'en');
  const t = useMemo(() => (en, hi) => (lang === 'hi' && hi ? hi : en), [lang]);
  // <html lang> drives screen-reader pronunciation, map/place language, catalogue cache keys and API Accept-Language.
  useEffect(() => { localStorage.setItem('dialoo-lang', lang); document.documentElement.lang = lang === 'hi' ? 'hi' : 'en'; }, [lang]);
  return (
    <LangContext.Provider value={{ lang, t }}>
      <ToastHost><React.Suspense fallback={<LoadingPage />}><Gate lang={lang} setLang={setLang} /></React.Suspense></ToastHost>
    </LangContext.Provider>
  );
}

/**
 * Decides what to show: Terms (always reachable), Login, or - after sign-in - ONE of two completely separate apps:
 * the Consumer app or the Dialoo Partner app. The side is chosen on the login screen and bound to the session by the server (user.actor).
 */
function Gate({ lang, setLang }) {
  const t = (en, hi) => (lang === 'hi' && hi ? hi : en);
  const toast = useToast(); const route = useRoute();
  const [view, setView] = useState(() => {
    if (getToken()) return 'loading';
    // Links from the public service pages open listings and profiles as a guest; booking still asks for sign-in.
    if (PUBLIC_DEEP_LINKS.includes(parseHash().path[0])) sessionStorage.setItem('dialoo-guest', '1');
    return sessionStorage.getItem('dialoo-guest') ? 'app' : 'login';
  });
  const [user, setUser] = useState(null);
  useEffect(() => { if (view !== 'loading') return; authApi.me().then((u) => { setUser(u); setView(u.needs_completion ? 'complete' : 'app'); }).catch(() => { setSession(null); setView('login'); }); }, []); // eslint-disable-line
  // The server refuses every protected call for a legacy account until it completes registration (name + password).
  useEffect(() => {
    const onIncomplete = () => { if (!getToken()) return; authApi.me().then((u) => { setUser(u); if (u.needs_completion) setView('complete'); }).catch(() => {}); };
    window.addEventListener('dialoo-profile-incomplete', onIncomplete);
    return () => window.removeEventListener('dialoo-profile-incomplete', onIncomplete);
  }, []);

  const needLogin = () => { sessionStorage.removeItem('dialoo-guest'); setView('login'); };
  const logout = async () => { await authApi.logout(); sessionStorage.removeItem('dialoo-guest'); setUser(null); setView('login'); go('/'); };
  const switchTo = async (side) => {
    const msg = side === 'provider' ? t('You will be logged out and taken to the Dialoo Partner login. Continue?', 'आप लॉग आउट होकर Dialoo पार्टनर लॉगिन पर जाएँगे। आगे बढ़ें?') : t('You will be logged out and taken to the Customer login. Continue?', 'आप लॉग आउट होकर कस्टमर लॉगिन पर जाएँगे। आगे बढ़ें?');
    if (!window.confirm(msg)) return;
    localStorage.setItem('dialoo-intent', side); await logout();
  };
  const role = { actor: user?.actor === 'PROVIDER' ? 'PROVIDER' : 'CUSTOMER', switchToPartner: () => switchTo('provider') };

  if (route.path[0] === 'terms') return <TermsPage setLang={setLang} />;
  if (route.path[0] === 'delete-account') return <DeleteAccountPage setLang={setLang} />;
  if (view === 'loading') return <div className="splash"><img src="/dialoo-logo.jpeg" alt="Dialoo" /></div>;
  if (view === 'complete') return <LoginPage lang={lang} setLang={setLang} completeUser={user || {}} onLogout={logout} onSuccess={(u) => { setUser(u); setView('app'); go(u.actor === 'PROVIDER' ? '/pro' : '/'); toast(t('Your account is ready.', 'आपका अकाउंट तैयार है।'), 'ok'); }} />;
  if (view === 'login') return <LoginPage lang={lang} setLang={setLang} onSuccess={(u) => { setUser(u); setView('app'); go(u.actor === 'PROVIDER' ? '/pro' : '/'); toast(t('Welcome to Dialoo!', 'Dialoo में आपका स्वागत है!'), 'ok'); }} onGuest={() => { sessionStorage.setItem('dialoo-guest', '1'); setView('app'); go('/'); }} />;
  if (role.actor === 'PROVIDER') return <RoleContext.Provider value={role}><PartnerShell lang={lang} setLang={setLang} user={user} onLogout={logout} onSwitchToCustomer={() => switchTo('customer')} /></RoleContext.Provider>;
  return <RoleContext.Provider value={role}><LocationProvider user={user}><ConsumerShell key={user?.id ?? 'guest'} lang={lang} setLang={setLang} user={user} onNeedLogin={needLogin} onLogout={logout} onUserUpdated={setUser} /></LocationProvider></RoleContext.Provider>;
}

function ConsumerShell({ lang, setLang, user, onNeedLogin, onLogout, onUserUpdated }) {
  const t = (en, hi) => (lang === 'hi' && hi ? hi : en);
  const toast = useToast(); const route = useRoute();
  const [flags, setFlags] = useState({});
  const { city, pos: servicePos } = useLocation();     // the ONE location system: selected service location + the city derived from it
  const [q, setQ] = useState(''); const [bell, setBell] = useState(false); const [target, setTarget] = useState(null);
  const [active, setActive] = useState([]);
  const [favs, toggleFav] = useFavourites(!!user);
  const role = useContext(RoleContext);
  useEffect(() => { catalogApi.flags().then(setFlags).catch(() => {}); }, []);
  usePolling(() => customerApi.bookings().then((b) => setActive(b.filter((x) => ACTIVE.includes(x.status)))), 10000, [user], !!user);

  const needLogin = onNeedLogin; const logout = onLogout;
  // Partner-only pages do not exist in the consumer app.
  useEffect(() => { if (route.path[0] === 'pro' || route.path[0] === 'become-provider') go('/'); }, [route.path[0]]); // eslint-disable-line
  const book = (provider, serviceId) => { if (!user) { toast(t('Please sign in to book', 'बुक करने के लिए साइन इन करें'), 'info'); return needLogin(); } setTarget({ provider, serviceId }); };

  const [p0, p1] = route.path;
  const rebook = async (booking) => {
    try {
      const provider = await catalogApi.provider(booking.provider_id);
      const serviceId = provider.services?.find((service) => String(service.id) === String(booking.service_id))?.id;
      if (booking.service_id && !serviceId) {
        toast(t('Choose a currently available service.', 'अभी उपलब्ध सर्विस चुनें।'), 'info');
      }
      book(provider, serviceId);
    } catch (error) {
      toast(error.message, 'err');
    }
  };

  let page;
  if (!p0) page = <Home city={city} user={user} favs={favs} onFav={toggleFav} onBook={book} flags={flags} userPos={servicePos} />;
  else if (p0 === 'browse') page = <Browse query={route.query} city={city} favs={favs} onFav={toggleFav} onBook={book} userPos={servicePos} />;
  else if (p0 === 'provider') page = <ProviderPage id={p1} fav={favs.includes(Number(p1))} onFav={toggleFav} onBook={(p, s) => book({ ...p, price_from: p.price_from }, s)} />;
  else if (p0 === 'bookings') page = user ? <Bookings onRebook={rebook} /> : <Profile user={null} favs={[]} onNeedLogin={needLogin} />;
  else if (p0 === 'booking') page = user ? <Tracking id={p1} onRebook={rebook} /> : <Profile user={null} favs={[]} onNeedLogin={needLogin} />;
  else if (p0 === 'notifications') page = user ? <><h1 className="page-title">{t('Notifications', 'सूचनाएँ')}</h1><NotificationList /></> : <Profile user={null} favs={[]} onNeedLogin={needLogin} />;
  else if (p0 === 'emergency') page = <Emergency user={user} onNeedLogin={needLogin} />;
  else if (p0 === 'rentals') page = <Rentals user={user} onNeedLogin={needLogin} city={city} />;
  else if (p0 === 'projects') page = <Projects user={user} onNeedLogin={needLogin} city={city} />;
  else if (p0 === 'pro' || p0 === 'become-provider') page = null;
  else if (p0 === 'profile') page = <Profile user={user} onUserUpdated={onUserUpdated} favs={favs} onFav={toggleFav} onBook={book} onLogout={logout} onNeedLogin={needLogin} lang={lang} setLang={setLang} />;
  else page = <div className="empty"><h3>{t('Page not found', 'पेज नहीं मिला')}</h3><button className="btn primary" onClick={() => go('/')}>{t('Home', 'होम')}</button></div>;

  const live = active[0];
  const items = [
    { to: '/', icon: House, label: t('Home', 'होम'), on: !p0 },
    { to: '/browse', icon: Compass, label: t('Explore', 'खोजें'), on: p0 === 'browse' },
    { to: '/bookings', icon: ClipboardList, label: t('Bookings', 'बुकिंग'), on: p0 === 'bookings' || p0 === 'booking', count: active.length },
  ];
  const initials = (user?.full_name || '').trim().split(/\s+/).slice(0, 2).map((w) => w[0]).join('').toUpperCase() || 'U';
  // Account and the other account pages live in the profile menu (the bottom "More" sheet on mobile).
  const menu = [
    user ? { to: '/profile', icon: UserRound, label: t('My account', 'मेरा अकाउंट'), on: p0 === 'profile' } : { key: 'signin', icon: LogIn, label: t('Sign in', 'साइन इन'), onClick: needLogin },
    ...(user ? [{ to: '/notifications', icon: BellRing, label: t('Notifications', 'सूचनाएँ'), on: p0 === 'notifications' }] : []),
    { sep: true },
    { to: '/rentals', icon: Tractor, label: t('Equipment rentals', 'उपकरण किराये'), on: p0 === 'rentals' },
    { to: '/projects', icon: Construction, label: t('Projects', 'प्रोजेक्ट'), on: p0 === 'projects' },
    { to: '/emergency', icon: Siren, label: t('Emergency help', 'इमरजेंसी मदद'), on: p0 === 'emergency' },
    { sep: true },
    { key: 'lang', icon: Languages, label: lang === 'en' ? 'हिन्दी में बदलें' : 'Switch to English', onClick: () => setLang(lang === 'en' ? 'hi' : 'en') },
    { to: '/terms', icon: FileText, label: t('Terms & Privacy', 'शर्तें और गोपनीयता') },
    ...(user ? [
      { key: 'partner', icon: Handshake, label: t('Switch to Dialoo Partner login', 'Dialoo पार्टनर लॉगिन पर जाएँ'), onClick: role.switchToPartner },
      { sep: true },
      { key: 'logout', icon: LogOut, label: t('Log out', 'लॉग आउट'), onClick: logout, danger: true },
    ] : []),
  ];

  return (
    <div className="shell app-shell">
      <OfflineBanner />
      <TopNav
        homeTo="/" homeLabel={t('Dialoo home', 'Dialoo होम')} navLabel={t('Main', 'मुख्य नेविगेशन')}
        left={<LocationSelector />}
        center={<div className="top-search"><SearchBox value={q} onChange={setQ} onSubmit={(v) => go(`/browse?q=${encodeURIComponent(v)}`)} /></div>}
        items={items}
        actions={<>
          <button className="icon-btn lang" onClick={() => setLang(lang === 'en' ? 'hi' : 'en')} aria-label={t('Change language', 'भाषा बदलें')}><Languages size={17} aria-hidden="true" /><span>{lang === 'en' ? 'हि' : 'EN'}</span></button>
          {user ? <Bell signedIn onOpen={() => setBell(true)} /> : <button className="btn primary sm tn-signin" onClick={needLogin}>{t('Sign in', 'साइन इन')}</button>}
        </>}
        menu={menu}
        menuHeader={user ? { title: user.full_name, subtitle: user.phone } : null}
        menuLabel={user ? t('My account', 'मेरा अकाउंट') : t('Account menu', 'अकाउंट मेन्यू')}
        menuTrigger={user ? <span className="avatar-btn" aria-hidden="true">{initials}</span> : <span className="avatar-btn guest" aria-hidden="true"><UserRound size={18} /></span>}
        bottomItems={[...items, { to: '/profile', icon: UserRound, label: t('Account', 'अकाउंट'), on: p0 === 'profile' }]}
      />
      <main className={`content ${!p0 || p0 === 'browse' || p0 === 'bookings' || p0 === 'rentals' || p0 === 'projects' ? 'wide' : 'narrow'}`}>{(!p0 || p0 === 'browse' || p0 === 'profile') && <LocationNotices />}{<React.Suspense fallback={<LoadingPage />}>{page}</React.Suspense>}</main>

      {live && p0 !== 'booking' && (
        <button className="live-bar" onClick={() => go(`/booking/${live.id}`)}>
          <span className="pulse" /><div><b>{live.business_name}</b><em>{active.length > 1 ? `${active.length} ${t('active bookings', 'चालू बुकिंग')}` : `#${live.booking_code}`}</em></div><StatusBadge status={live.status} /><i>{t('Track', 'ट्रैक')}<ChevronRight size={16} aria-hidden="true" /></i>
        </button>
      )}

      <Sheet open={bell} onClose={() => setBell(false)} title={t('Notifications', 'सूचनाएँ')}><NotificationList onNavigate={(n) => { setBell(false); if (n.entity_type === 'BOOKING') go(`/booking/${n.entity_id}`); }} /></Sheet>
      <Checkout target={target} user={user} onClose={() => setTarget(null)} />
    </div>
  );
}
