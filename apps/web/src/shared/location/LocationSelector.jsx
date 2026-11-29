import React, { useState } from 'react';
import { ChevronDown, LocateFixed, MapPin, X } from 'lucide-react';
import { useT, useToast } from '../ui.jsx';
import { shortAddress, titleFor } from './geoMath.js';
import { useLocation } from './locationContext.js';
import { gpsErrorText, serviceNotice } from './texts.js';

/** Header control: icon, "Service location" caption, label, short address, chevron, availability dot. Opens the unified selector. */
export function LocationSelector() {
  const t = useT(); const { selected, serviceability, resolving, current, ready, openSelector } = useLocation();
  const busy = !ready || resolving || (!selected && current.status === 'loading');
  const st = serviceability.status;
  const dot = !selected ? '' : st === 'OUTSIDE_COVERAGE' ? 'bad' : st === 'SERVICEABLE' || st === 'NO_PARTNERS_AVAILABLE' ? 'ok' : st === 'checking' ? 'wait' : 'warn';
  const title = selected ? titleFor(selected, t) : t('Select location', 'लोकेशन चुनें');
  const line = selected ? shortAddress(selected) : t('Tap to set where you need service', 'जहाँ सर्विस चाहिए वह सेट करें');
  const approx = selected?.lowAccuracy ? t('Approximate', 'अनुमानित') : '';
  return (
    <button type="button" className={`locsel ${selected ? '' : 'empty'}`} onClick={() => openSelector()} aria-haspopup="dialog"
      aria-label={`${t('Service location', 'सर्विस लोकेशन')}: ${title}, ${line}. ${t('Change', 'बदलें')}`}>
      <span className="locsel-ico">{busy ? <span className="lp-spin" aria-hidden="true" /> : <MapPin size={18} aria-hidden="true" />}{dot && <i className={`dot ${dot}`} aria-hidden="true" />}</span>
      <span className="locsel-txt"><small>{t('Service location', 'सर्विस लोकेशन')}</small><b>{title}{approx && <em> · {approx}</em>}</b><span>{line}</span></span>
      <ChevronDown size={16} aria-hidden="true" className="locsel-chev" />
    </button>
  );
}

/**
 * Non-blocking prompts under the header. Never modal, never repeated: dismissing hides them for the session, and the "different place" suggestion
 * is also remembered for a day (store). Login and browsing are never blocked by location.
 */
export function LocationNotices() {
  const t = useT(); const toast = useToast();
  const { store, selected, current, suggestion, ready, openSelector, serviceability } = useLocation();
  const [hidePerm, setHidePerm] = useState(false); const [busy, setBusy] = useState(false); const [err, setErr] = useState('');

  const allow = async () => {
    setBusy(true); setErr('');
    const r = await store.locateAsSelection({ confirmed: false });          // detect, show it, let the customer confirm: never saved until confirmed
    setBusy(false);
    if (!r.ok) setErr(gpsErrorText(r.error, t));
  };

  if (suggestion) {
    return (
      <div className="lnote" role="status">
        <LocateFixed size={18} aria-hidden="true" />
        <p>{t("You're currently in a different location. Would you like to update your service location?", 'आप अभी किसी दूसरी लोकेशन पर हैं। क्या सर्विस लोकेशन अपडेट करें?')}</p>
        <div className="row gap wrap"><button type="button" className="btn primary sm" onClick={async () => { const r = await store.acceptSuggestion(); if (!r.ok) toast(gpsErrorText(r.error, t), 'err'); }}>{t('Update location', 'लोकेशन अपडेट करें')}</button>
          <button type="button" className="btn ghost sm" onClick={() => store.dismissSuggestion()}>{t('Keep current selection', 'मौजूदा चुनाव रखें')}</button></div>
      </div>
    );
  }
  if (selected && !selected.confirmed && selected.source === 'GPS') {
    return (
      <div className="lnote" role="status">
        <LocateFixed size={18} aria-hidden="true" />
        <p>{t('We detected your location. Is this right?', 'हमने आपकी लोकेशन पता की। क्या यह सही है?')}</p>
        <div className="row gap wrap"><button type="button" className="btn primary sm" onClick={() => store.select({ ...selected, confirmed: true, needsCheck: false, serviceable: serviceability.status !== 'OUTSIDE_COVERAGE' })}>{t('Yes, confirm', 'हाँ, सही है')}</button>
          <button type="button" className="btn ghost sm" onClick={() => openSelector()}>{t('Change', 'बदलें')}</button></div>
      </div>
    );
  }
  if (!selected && ready && !hidePerm) {
    const denied = current.permission === 'denied' || current.permission === 'unavailable';
    return (
      <div className="lnote" role="region" aria-label={t('Location', 'लोकेशन')}>
        <LocateFixed size={18} aria-hidden="true" />
        <div className="grow"><p><b>{denied ? t('Location access is off', 'लोकेशन एक्सेस बंद है') : t('Find Dialoo Partners near you', 'अपने पास के Dialoo पार्टनर खोजें')}</b></p>
          <p className="muted">{denied ? gpsErrorText('DENIED', t) : t('Allow location so we can show partners and services in your area. We use it only when you open the app, never in the background.', 'अपने इलाके के पार्टनर और सर्विस दिखाने के लिए लोकेशन की अनुमति दें। इसका इस्तेमाल सिर्फ़ ऐप खोलने पर होता है, बैकग्राउंड में नहीं।')}</p>
          {err && <p className="error" role="alert">{err}</p>}</div>
        <div className="row gap wrap">{!denied && <button type="button" className="btn primary sm" onClick={allow} disabled={busy}>{busy ? t('Please wait…', 'कृपया रुकें…') : t('Allow location', 'लोकेशन की अनुमति दें')}</button>}
          <button type="button" className="btn outline sm" onClick={() => openSelector()}>{t('Choose manually', 'खुद चुनें')}</button></div>
        <button type="button" className="icon-btn lnote-x" onClick={() => setHidePerm(true)} aria-label={t('Dismiss', 'बंद करें')}><X size={15} aria-hidden="true" /></button>
      </div>
    );
  }
  return null;
}

/** Shown on Home / Browse when the selected place is outside coverage (or availability is limited). Offers the real next steps only. */
export function ServiceabilityNotice({ category = false, status }) {
  const t = useT(); const { serviceability, selected, openSelector } = useLocation();
  const st = status ?? serviceability.status;
  const n = serviceNotice(st, t);
  if (!selected || !n || (n.tone === 'info' && !category)) return null;
  const outside = st === 'OUTSIDE_COVERAGE';
  return (
    <div className={`snote ${n.tone}`} role="status">
      <p><b>{n.title}</b></p>
      {outside && <p className="muted">{t('Try a different location, or see where Dialoo is available.', 'दूसरी लोकेशन चुनें, या देखें Dialoo कहाँ उपलब्ध है।')}</p>}
      {outside && <div className="row gap wrap"><button type="button" className="btn primary sm" onClick={() => openSelector()}>{t('Change location', 'लोकेशन बदलें')}</button><button type="button" className="btn outline sm" onClick={() => openSelector('areas')}>{t('Explore available service areas', 'उपलब्ध सर्विस एरिया देखें')}</button></div>}
    </div>
  );
}
