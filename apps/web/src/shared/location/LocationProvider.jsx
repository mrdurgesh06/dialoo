import React, { useCallback, useEffect, useMemo, useRef, useState, useSyncExternalStore } from 'react';
import '../../styles/location.css';
import { catalogApi, customerApi, geoApi } from '../api.js';
import { getPermissionState, getPosition } from '../native.js';
import { createLocationStore } from './locationStore.js';
import LocationUI from './LocationUI.jsx';
import { LocationContext as Ctx } from './locationContext.js';

export { useCurrentLocation, useLocation, useServiceLocation } from './locationContext.js';

/**
 * The single owner of customer location state for the consumer app. Mount it once (inside the language + toast providers).
 * Everything else reads it through useLocation() / useServiceLocation() / useCurrentLocation(): no component fetches GPS or
 * keeps its own copy of the selected location, saved addresses or recent places.
 */
export function LocationProvider({ user, children }) {
  const ref = useRef(null);
  if (!ref.current) {
    ref.current = createLocationStore({
      api: {
        serviceLocation: customerApi.serviceLocation, saveServiceLocation: customerApi.saveServiceLocation, addresses: customerApi.addresses,
        addAddress: customerApi.addAddress, updateAddress: customerApi.updateAddress, deleteAddress: customerApi.deleteAddress, setDefault: customerApi.setDefault,
        reverse: geoApi.reverse, serviceability: geoApi.serviceability,
      },
      position: { get: (o) => getPosition(o?.timeout), permission: getPermissionState },
      storage: window.localStorage, session: window.sessionStorage,
    });
  }
  const store = ref.current;
  const state = useSyncExternalStore(store.subscribe, store.getState, store.getState);
  const [cities, setCities] = useState([]); const [cfg, setCfg] = useState({});
  const [ui, setUi] = useState({ selector: false, section: null });
  const flowDone = useRef(null); const [flow, setFlow] = useState(null);

  useEffect(() => { store.start({ userId: user?.id ?? 'guest', authed: !!user }); }, [user?.id]); // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => () => store.clearAccount(), [store]);                  // logout / leaving the consumer app: forget this account's location on this device
  useEffect(() => { catalogApi.cities().then(setCities).catch(() => {}); }, []);
  useEffect(() => { if (user) customerApi.trackingConfig().then(setCfg).catch(() => {}); }, [user?.id]);

  const openSelector = useCallback((section = null) => setUi({ selector: true, section }), []);
  const closeSelector = useCallback(() => setUi({ selector: false, section: null }), []);
  /** Opens the map -> details flow. Resolves with the result, or null when the customer backs out. mode: 'browse' | 'address' | 'booking' */
  const openFlow = useCallback((opts) => new Promise((resolve) => { flowDone.current = resolve; setFlow(opts); }), []);
  const finishFlow = useCallback((res) => { setFlow(null); const r = flowDone.current; flowDone.current = null; if (r) r(res || null); }, []);

  const selected = state.selected;
  const city = useMemo(() => {
    const id = selected?.cityId ?? (state.serviceability.status !== 'OUTSIDE_COVERAGE' ? state.serviceability.cityId : null);
    return id ? cities.find((c) => c.id === id) || null : null;
  }, [selected?.cityId, state.serviceability.cityId, state.serviceability.status, cities]);

  const value = useMemo(() => ({
    ...state, store, user, cities, city, openSelector, closeSelector, openFlow, ui, debounceMs: Number(cfg.autocompleteDebounceMs) || 400,
    pos: selected ? { lat: selected.lat, lng: selected.lng } : null,           // the SERVICE location (never the raw GPS fix)
    outside: state.serviceability.status === 'OUTSIDE_COVERAGE',
  }), [state, store, user, cities, city, openSelector, closeSelector, openFlow, ui, selected, cfg.autocompleteDebounceMs]);

  return (
    <Ctx.Provider value={value}>
      {children}
      <LocationUI ui={ui} closeSelector={closeSelector} flow={flow} finishFlow={finishFlow} />
    </Ctx.Provider>
  );
}
