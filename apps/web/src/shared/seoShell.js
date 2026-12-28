/* Search-engine hygiene for the app shell (index.html). The shell's static head tags describe the home page "/".
   Any other path that reaches the shell (the admin panel, or an unknown URL served by the host's catch-all rewrite) must not be
   indexed, and a static SEO page requested without its trailing slash is sent to the real page. */
const STATIC_PAGE = /^\/(?:hi(?:\/|$)|(?:hi\/)?(?:services|cities|city|professionals|about|how-it-works|become-a-partner|contact|help|faq|privacy-policy|terms|partner-terms|cancellation-refund-policy)(?:\/|$))/;

export function applyShellSeo(loc = window.location, doc = document, storage = window.localStorage, history = window.history) {
  const path = loc.pathname;
  if (path !== '/' && !path.endsWith('/') && STATIC_PAGE.test(path)) {
    loc.replace(`${path}/${loc.search}${loc.hash}`);
    return 'redirect';
  }
  // Hindi static pages open the app with ?lang=hi: keep the existing language switch as the single source of truth.
  const params = new URLSearchParams(loc.search);
  const lang = params.get('lang');
  if (lang === 'hi' || lang === 'en') {
    try { storage.setItem('dialoo-lang', lang); } catch { /* storage blocked */ }
    params.delete('lang');
    const rest = params.toString();
    history.replaceState(history.state, '', `${path}${rest ? `?${rest}` : ''}${loc.hash}`);
  }
  if (path !== '/') {
    let robots = doc.querySelector('meta[name="robots"]');
    if (!robots) { robots = doc.createElement('meta'); robots.setAttribute('name', 'robots'); doc.head.appendChild(robots); }
    robots.setAttribute('content', 'noindex, nofollow');
    doc.querySelectorAll('link[rel="canonical"], link[rel="alternate"][hreflang]').forEach((el) => el.remove());
    return 'noindex';
  }
  return 'home';
}

/** Hash routes that SEO pages link to: browsing them should not hit the sign-in wall. */
export const PUBLIC_DEEP_LINKS = ['browse', 'provider'];
