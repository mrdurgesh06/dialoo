import { createContext, useContext } from 'react';

export const LocationContext = createContext(null);

export const useLocation = () => { const v = useContext(LocationContext); if (!v) throw new Error('useLocation must be used inside <LocationProvider>'); return v; };
/** Where services are discovered and booked: selected location, derived city, serviceability, and the actions that change them. */
export const useServiceLocation = () => { const v = useLocation(); return { selected: v.selected, city: v.city, pos: v.pos, serviceability: v.serviceability, outside: v.outside, resolving: v.resolving, select: v.store.select, openSelector: v.openSelector }; };
/** Where the phone is (GPS). One shared, de-duplicated detector; never moves the service location by itself. */
export const useCurrentLocation = () => { const v = useLocation(); return { ...v.current, detect: () => v.store.detectCurrent({ force: true }), refreshPermission: v.store.permission }; };
