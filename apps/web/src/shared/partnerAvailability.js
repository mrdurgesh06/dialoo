import { useEffect, useState } from 'react';

/**
 * Keeps the Partner "Online / Offline" state in step between the navbar switch and the dashboard switch.
 * The value always comes from the server (provider summary / availability endpoint); null means unknown or not an approved partner.
 */
const EVENT = 'dialoo:partner-availability';
let current = null;

export function publishAvailability(value, changed = false) {
  current = value;
  window.dispatchEvent(new CustomEvent(EVENT, { detail: { value, changed } }));
}

export function usePartnerAvailability() {
  const [value, setValue] = useState(current);
  useEffect(() => {
    const on = (event) => setValue(event.detail.value);
    window.addEventListener(EVENT, on);
    setValue(current);
    return () => window.removeEventListener(EVENT, on);
  }, []);
  return value;
}

/** Calls fn when the availability was changed by a switch somewhere else (not on every refresh). */
export function onAvailabilityChanged(fn) {
  const on = (event) => { if (event.detail.changed) fn(event.detail.value); };
  window.addEventListener(EVENT, on);
  return () => window.removeEventListener(EVENT, on);
}
