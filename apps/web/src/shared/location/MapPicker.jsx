import React, { useCallback, useEffect, useRef, useState } from 'react';
import { LocateFixed, MapPin, TriangleAlert } from 'lucide-react';
import { loadLibrary, MAP_ID, mapsAuthFailed, mapsConfigured } from '../maps/googleMaps.js';
import { useT } from '../ui.jsx';
import { LOW_ACCURACY_M, distanceMeters } from './geoMath.js';
import { useLocation } from './locationContext.js';
import PlaceSearch from './PlaceSearch.jsx';
import { gpsErrorText, mapsDownText } from './texts.js';

/**
 * Premium map confirmation: ONE stable map instance, fixed centre pin, search, current-location button, accuracy circle and a confirmation panel.
 * Cost rules: reverse geocoding only after the map has been still for ~350 ms following a user move (never per move event), stale answers are
 * dropped, repeated lookups of the same spot are de-duplicated by the store, and no Routes API call is ever made here.
 * If Google Maps cannot load, the same confirmation panel still works with GPS or search, and the caller can fall back to typing the address.
 * props: initial {lat,lng,accuracy?,source?} (pinned) | startAt {lat,lng} (not pinned) ; onConfirm(result) ; onManual() optional
 */
export default function MapPicker({ initial, startAt, debounceMs, confirmText, onConfirm, onManual }) {
  const t = useT(); const { store, selected } = useLocation();
  const el = useRef(null); const searchRef = useRef(null);
  const S = useRef({ map: null, circle: null, interacted: false, lastRev: null, seq: 0, timer: null });
  const [ready, setReady] = useState(false); const [down, setDown] = useState(mapsConfigured() ? null : 'NO_KEY');
  const [center, setCenter] = useState(initial || startAt || null); const [pinSet, setPinSet] = useState(!!initial);
  const [place, setPlace] = useState(initial?.place || null); const [busy, setBusy] = useState(false); const [err, setErr] = useState('');
  const [acc, setAcc] = useState(initial?.accuracy ?? null); const [source, setSource] = useState(initial?.source || 'MAP');
  const [gpsBusy, setGpsBusy] = useState(false); const [gpsErr, setGpsErr] = useState('');
  const bias = center || (selected ? { lat: selected.lat, lng: selected.lng } : null);

  const lookup = useCallback((pos, now = false) => {
    clearTimeout(S.current.timer);
    const run = async () => {
      const my = ++S.current.seq; setBusy(true); setErr('');
      const p = await store.reverse(pos);
      if (my !== S.current.seq) return;                          // the pin moved again while this was in flight
      setBusy(false);
      if (p) { S.current.lastRev = pos; setPlace(p); } else { setPlace(null); setErr(t('Could not read the address for this spot. You can type it on the next step.', 'इस जगह का पता नहीं मिला। अगले स्टेप में खुद लिख सकते हैं।')); }
    };
    if (now) run(); else S.current.timer = setTimeout(run, 350);
  }, [store]); // eslint-disable-line react-hooks/exhaustive-deps

  const drawCircle = useCallback(async (pos, radius) => {
    const map = S.current.map; if (!map) return;
    const { Circle } = await loadLibrary('maps');
    if (S.current.circle) S.current.circle.setMap(null);
    S.current.circle = radius ? new Circle({ map, center: pos, radius: Math.max(15, radius), strokeColor: '#155DFC', strokeOpacity: 0.5, strokeWeight: 1, fillColor: '#155DFC', fillOpacity: 0.12, clickable: false }) : null;
  }, []);

  // one map for the life of this screen
  useEffect(() => {
    if (down) return undefined;
    let dead = false;
    const authFail = () => setDown('AUTH');
    window.addEventListener('dialoo-maps-auth-failed', authFail);
    (async () => {
      try {
        const { Map } = await loadLibrary('maps');
        if (dead || !el.current) return;
        if (mapsAuthFailed()) { setDown('AUTH'); return; }
        const c = initial || startAt || { lat: 26.85, lng: 80.95 };
        const map = new Map(el.current, { center: c, zoom: initial ? 17 : startAt ? 16 : 12, mapId: MAP_ID, disableDefaultUI: true, zoomControl: true, gestureHandling: 'greedy', clickableIcons: false });
        S.current.map = map;
        map.addListener('dragstart', () => { S.current.interacted = true; setSource('MAP'); setAcc(null); if (S.current.circle) { S.current.circle.setMap(null); S.current.circle = null; } });
        map.addListener('zoom_changed', () => { S.current.interacted = true; });
        map.addListener('idle', () => {
          const m = map.getCenter(); const pos = { lat: m.lat(), lng: m.lng() };
          setCenter(pos);
          if (S.current.interacted && (!S.current.lastRev || distanceMeters(S.current.lastRev, pos) > 15)) { S.current.interacted = false; setPinSet(true); lookup(pos); }
        });
        setReady(true);
        if (initial) { if (!initial.place) lookup(initial, true); if (initial.accuracy) drawCircle(initial, initial.accuracy); }
      } catch { if (!dead) setDown(navigator.onLine === false ? 'OFFLINE' : 'LOAD_FAILED'); }
    })();
    return () => { dead = true; window.removeEventListener('dialoo-maps-auth-failed', authFail); clearTimeout(S.current.timer); if (S.current.circle) S.current.circle.setMap(null); };
  }, []); // eslint-disable-line react-hooks/exhaustive-deps

  const goTo = useCallback((pos, { zoom = 17, src = 'SEARCH', accuracy = null } = {}) => {
    setCenter(pos); setPinSet(true); setSource(src); setAcc(accuracy);
    const m = S.current.map;
    if (m) { S.current.interacted = true; m.setZoom(zoom); m.panTo(pos); drawCircle(pos, accuracy); } else lookup(pos, true);
  }, [lookup, drawCircle]);

  const locate = async () => {
    setGpsBusy(true); setGpsErr('');
    const cur = await store.detectCurrent({ force: true });
    setGpsBusy(false);
    if (cur.status === 'ok') goTo(cur.pos, { src: 'GPS', accuracy: cur.accuracy }); else setGpsErr(gpsErrorText(cur.error, t));
  };

  const low = acc != null && acc > LOW_ACCURACY_M;
  const confirm = () => onConfirm({ lat: center.lat, lng: center.lng, place, placeId: place?.placeId || null, source, accuracy: acc, lowAccuracy: low });
  const line = place ? [place.city, place.state, place.pincode].filter(Boolean).join(', ') : '';

  return (
    <div className="lp">
      <PlaceSearch bias={bias} debounceMs={debounceMs} inputRef={searchRef} onPick={(p) => goTo({ lat: p.lat, lng: p.lng }, { src: 'SEARCH' })} />
      {!down ? (
        <div className="lp-mapwrap">
          <div className="lp-map" ref={el} role="application" aria-label={t('Map. Move it to place the pin on your exact location.', 'मैप। पिन को अपनी सही लोकेशन पर रखने के लिए हिलाएँ।')} />
          <div className="lp-pin" aria-hidden="true"><MapPin size={40} fill="var(--orange)" color="#fff" /></div>
          <button type="button" className="lp-gps" onClick={locate} disabled={gpsBusy} aria-label={t('Use my current location', 'मेरी मौजूदा लोकेशन इस्तेमाल करें')}><LocateFixed size={19} aria-hidden="true" /></button>
          {!ready && <div className="lp-loading"><span className="skel" />{t('Loading map…', 'मैप लोड हो रहा है…')}</div>}
          <p className="lp-hint">{t('Move the map to adjust your location', 'अपनी लोकेशन ठीक करने के लिए मैप हिलाएँ')}</p>
        </div>
      ) : (
        <div className="lp-down" role="status"><TriangleAlert size={18} aria-hidden="true" /><div><p>{mapsDownText(down, t)}</p>
          <div className="row gap wrap"><button type="button" className="btn outline sm" onClick={locate} disabled={gpsBusy}><LocateFixed size={15} aria-hidden="true" />{gpsBusy ? t('Please wait…', 'कृपया रुकें…') : t('Use current location', 'मौजूदा लोकेशन')}</button>{onManual && <button type="button" className="btn ghost sm" onClick={onManual}>{t('Type address instead', 'पता खुद लिखें')}</button>}</div></div></div>
      )}
      {gpsErr && <p className="error" role="alert">{gpsErr}</p>}

      <div className="lp-confirm" aria-live="polite">
        {pinSet ? (
          <>
            <div className="lp-confirm-head"><MapPin size={18} aria-hidden="true" />
              <div className="grow">{busy && !place ? <><span className="skel line" /><span className="skel line" /></> : <><b>{place?.locality || place?.city || t('Selected location', 'चुनी हुई लोकेशन')}</b>{place?.formattedAddress && <p>{place.formattedAddress}</p>}{line && <small>{line}</small>}</>}</div>
              <button type="button" className="link" onClick={() => searchRef.current?.focus()}>{t('Change', 'बदलें')}</button>
            </div>
            {low && <p className="lp-warn"><TriangleAlert size={14} aria-hidden="true" /> {t(`Approximate location (about ${Math.round(acc)} m). Move the map to place the pin exactly.`, `करीब की लोकेशन (लगभग ${Math.round(acc)} मी.)। पिन सही जगह रखने के लिए मैप हिलाएँ।`)}</p>}
            {place && place.serviceable === false && <p className="lp-warn bad"><TriangleAlert size={14} aria-hidden="true" /> {t('Dialoo is not available at this location yet.', 'Dialoo अभी इस लोकेशन पर उपलब्ध नहीं है।')}</p>}
            {err && <p className="lp-warn">{err}</p>}
          </>
        ) : <p className="muted">{down ? t('Search for a place or use your current location.', 'कोई जगह खोजें या मौजूदा लोकेशन इस्तेमाल करें।') : t('Move the map or search to set your location.', 'लोकेशन सेट करने के लिए मैप हिलाएँ या खोजें।')}</p>}
        <button type="button" className="btn primary block lp-cta" onClick={confirm} disabled={!pinSet || busy}>{confirmText || t('Confirm location & continue', 'लोकेशन कन्फ़र्म करके आगे बढ़ें')}</button>
      </div>
    </div>
  );
}
