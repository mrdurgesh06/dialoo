import { Capacitor } from '@capacitor/core';
import { Geolocation } from '@capacitor/geolocation';
import { Haptics, ImpactStyle } from '@capacitor/haptics';
import { Network } from '@capacitor/network';
import { localError } from './localError.js';

export const isNative = () => { try { return Capacitor.isNativePlatform(); } catch { return false; } };

/** Vibrate lightly on important taps (native app only). */
export function haptic(style = 'light') {
  if (!isNative()) return;
  Haptics.impact({ style: style === 'medium' ? ImpactStyle.Medium : ImpactStyle.Light }).catch(() => {});
}

const reasonOf = (msg = '') => (/time.?out|timed out/i.test(msg) ? 'TIMEOUT' : /not enabled|disabled|services|unavailable|turned off/i.test(msg) ? 'UNAVAILABLE' : null);

/**
 * Current GPS position. Asks permission on first use (native) or uses the browser prompt (web).
 * Errors carry code DENIED | UNSUPPORTED | FAILED and, for FAILED, reason TIMEOUT | UNAVAILABLE (GPS switched off / no fix) when it can be told.
 */
export async function getPosition(timeout = 12000, maxAge = 30000) {
  if (isNative()) {
    let perm = await Geolocation.checkPermissions();
    const ok = (p) => p.location === 'granted' || p.coarseLocation === 'granted';
    if (!ok(perm)) {
      perm = await Geolocation.requestPermissions({ permissions: ['location'] });
      if (!ok(perm)) { const e = new Error(localError('Location permission denied')); e.code = 'DENIED'; throw e; }
    }
    try {
      const p = await Geolocation.getCurrentPosition({ enableHighAccuracy: true, timeout, maximumAge: maxAge });
      return { lat: p.coords.latitude, lng: p.coords.longitude, accuracy: p.coords.accuracy };
    } catch (err) { const e = new Error(localError('Could not get your location')); e.code = 'FAILED'; e.reason = reasonOf(err?.message); throw e; }
  }
  return new Promise((resolve, reject) => {
    if (!navigator.geolocation) { const e = new Error(localError('Location is not supported on this device')); e.code = 'UNSUPPORTED'; return reject(e); }
    navigator.geolocation.getCurrentPosition(
      (p) => resolve({ lat: p.coords.latitude, lng: p.coords.longitude, accuracy: p.coords.accuracy }),
      (err) => { const e = new Error(localError(err.code === 1 ? 'Location permission denied' : 'Could not get your location')); e.code = err.code === 1 ? 'DENIED' : 'FAILED'; e.reason = err.code === 3 ? 'TIMEOUT' : err.code === 2 ? 'UNAVAILABLE' : null; reject(e); },
      { enableHighAccuracy: true, timeout, maximumAge: maxAge },
    );
  });
}

/**
 * Location permission WITHOUT prompting: 'granted' | 'prompt' | 'denied' | 'unavailable' | 'unknown' (e.g. Safari has no Permissions API for geolocation).
 * Native 'denied' after a request means blocked: the person must open the phone's app settings.
 */
export async function getPermissionState() {
  try {
    if (isNative()) {
      const p = await Geolocation.checkPermissions();
      if (p.location === 'granted' || p.coarseLocation === 'granted') return 'granted';
      return p.location === 'denied' ? 'denied' : 'prompt';
    }
    if (!navigator.geolocation) return 'unavailable';
    if (!navigator.permissions?.query) return 'unknown';
    return (await navigator.permissions.query({ name: 'geolocation' })).state;
  } catch { return 'unknown'; }
}

/** Online/offline listener that also works inside the native WebView. Returns an unsubscribe function. */
export function watchNetwork(cb) {
  const on = () => cb(true), off = () => cb(false);
  window.addEventListener('online', on); window.addEventListener('offline', off);
  let handle = null;
  if (isNative()) Network.addListener('networkStatusChange', (s) => cb(!!s.connected)).then((h) => { handle = h; }).catch(() => {});
  return () => { window.removeEventListener('online', on); window.removeEventListener('offline', off); if (handle) handle.remove(); };
}
