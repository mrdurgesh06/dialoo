import { api, getToken, getSessionVersion } from './api.js';
import { StompClient } from './stomp.js';

const API_BASE = import.meta.env.VITE_API_BASE_URL || 'http://localhost:8080/api/v1';
/** https://host/api/v1 -> wss://host/ws/tracking (always TLS in production). */
export const wsUrl = () => `${API_BASE.replace(/\/api\/v1\/?$/, '').replace(/^http/i, 'ws')}/ws/tracking`;

let shared;
window.addEventListener('dialoo-session-changed', () => {
  const old = shared;
  shared = null;
  old?.client.deactivate();
});

export function acquireStomp(onState) {
  if (!shared) {
    const owner = { version: getSessionVersion(), listeners: new Set(), count: 0, lastState: 'idle' };
    shared = owner;
    owner.client = new StompClient({
      url: wsUrl(),
      getToken: async () => {
        if (owner !== shared) return null;
        try { await api('/tracking/config'); } catch { /* Offline reconnect can use the current token. */ }
        return owner === shared && owner.version === getSessionVersion() ? getToken() : null;
      },
      onState: (state) => {
        if (owner !== shared) return;
        owner.lastState = state;
        owner.listeners.forEach((listener) => listener(state));
      },
    });
    owner.client.activate();
  }
  const owner = shared;
  owner.count++;
  if (onState) { owner.listeners.add(onState); onState(owner.lastState); }
  let released = false;
  return {
    client: owner.client,
    release() {
      if (released) return;
      released = true;
      owner.listeners.delete(onState);
      if (--owner.count === 0 && owner === shared) {
        shared = null;
        owner.client.deactivate();
      }
    },
  };
}
