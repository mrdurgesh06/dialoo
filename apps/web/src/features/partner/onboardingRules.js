// Rules for the Dialoo Partner onboarding wizard. Pure functions, so they are unit-tested and shared by the
// wizard and "My Services & Pricing". The server checks the same rules again; these only give fast feedback.

/** Wizard steps 3-10. Steps 1 (create account) and 2 (registration OTP) happen at sign-up. */
export const STEPS = [
  { n: 3, key: 'business', en: 'Business details', hi: 'व्यवसाय की जानकारी' },
  { n: 4, key: 'categories', en: 'Categories', hi: 'श्रेणियाँ' },
  { n: 5, key: 'services', en: 'Services', hi: 'सेवाएँ' },
  { n: 6, key: 'pricing', en: 'Pricing', hi: 'कीमतें' },
  { n: 7, key: 'location', en: 'Location & hours', hi: 'लोकेशन और समय' },
  { n: 8, key: 'verification', en: 'Verification', hi: 'सत्यापन' },
  { n: 9, key: 'review', en: 'Review & submit', hi: 'जाँचें और भेजें' },
  { n: 10, key: 'done', en: 'Dashboard', hi: 'डैशबोर्ड' },
];

export const MAX_CATEGORIES = 10;
export const MAX_VISIT_CHARGE = 5000;

export const MODEL_LABELS = {
  FIXED: ['Fixed price', 'तय कीमत'],
  STARTING_FROM: ['Starting from', 'शुरुआती कीमत'],
  PER_HOUR: ['Per hour', 'प्रति घंटा'],
  PER_UNIT: ['Per unit', 'प्रति यूनिट'],
  INSPECTION: ['Inspection / visit charge', 'जाँच / विज़िट शुल्क'],
  CUSTOM_QUOTE: ['Custom quotation', 'कस्टम कोटेशन'],
};

export const MODEL_HELP = {
  FIXED: ['The customer pays exactly this price for the service.', 'ग्राहक इस सेवा के लिए यही कीमत देगा।'],
  STARTING_FROM: ['The lowest price. Any extra work needs the customer\'s approval in the app.', 'न्यूनतम कीमत। अतिरिक्त काम के लिए ऐप में ग्राहक की मंज़ूरी ज़रूरी है।'],
  PER_HOUR: ['Your hourly labour rate.', 'आपकी प्रति घंटा मज़दूरी।'],
  PER_UNIT: ['Your rate for each unit.', 'हर यूनिट की आपकी दर।'],
  INSPECTION: ['The visit/inspection fee. You quote the repair after inspecting; the customer approves it.', 'विज़िट/जाँच शुल्क। जाँच के बाद आप मरम्मत की कीमत बताएँगे; ग्राहक मंज़ूरी देगा।'],
  CUSTOM_QUOTE: ['You quote after understanding the job. The price here is the visit fee (can be 0).', 'काम समझकर आप कीमत बताएँगे। यहाँ की कीमत विज़िट शुल्क है (0 भी हो सकती है)।'],
};

export const emptyDraft = () => ({
  businessName: '', description: '', yearsExperience: '',
  categoryIds: [], primaryCategoryId: null,
  serviceIds: [], offers: {},
  city: '', address: '', latitude: null, longitude: null, serviceRadiusKm: '10', emergencyAvailable: false,
  schedule: [1, 2, 3, 4, 5, 6, 7].map((weekday) => ({ weekday, opens: weekday === 7 ? null : '09:00', closes: weekday === 7 ? null : '18:00' })),
  qualificationDeclared: false, termsAccepted: false,
});

const isInspection = (model) => model === 'INSPECTION' || model === 'CUSTOM_QUOTE';
const decimals = (value) => { const s = String(value); return s.includes('.') ? s.split('.')[1].length : 0; };

/** The offer a newly selected service starts with: the Admin's reference price and the basis's default model. */
export function defaultOffer(service) {
  const price = service.recommended_partner_price ?? service.base_price ?? '';
  return {
    pricingModel: service.allowed_pricing_models?.[0] || 'FIXED',
    price: price === null ? '' : String(price),
    visitCharge: '0',
    durationMinutes: service.duration_minutes ? String(service.duration_minutes) : '',
    materialsIncluded: false,
    experienceYears: '',
    notes: '',
    enabled: true,
  };
}

/** Problems with one offer, as [field, english, hindi] tuples. Empty when it is valid. */
export function offerProblems(service, offer) {
  const out = [];
  const models = service.allowed_pricing_models || ['FIXED'];
  if (!models.includes(offer.pricingModel)) out.push(['pricingModel', 'Choose a pricing model that fits this service.', 'इस सेवा के लिए सही मूल्य तरीका चुनें।']);
  const price = Number(offer.price);
  if (offer.price === '' || offer.price === null || !Number.isFinite(price) || price < 0) out.push(['price', 'Enter a price.', 'कीमत दर्ज करें।']);
  else if (decimals(offer.price) > 2) out.push(['price', 'Use at most two decimal places.', 'दशमलव के बाद अधिकतम दो अंक रखें।']);
  else if (offer.enabled !== false && price === 0 && offer.pricingModel !== 'CUSTOM_QUOTE') out.push(['price', 'The price must be above 0.', 'कीमत 0 से अधिक होनी चाहिए।']);
  else if (offer.enabled !== false) {
    if (service.min_partner_price != null && price < Number(service.min_partner_price)) out.push(['price', `The lowest allowed price is ₹${Number(service.min_partner_price)}.`, `न्यूनतम अनुमत कीमत ₹${Number(service.min_partner_price)} है।`]);
    if (service.max_partner_price != null && price > Number(service.max_partner_price)) out.push(['price', `The highest allowed price is ₹${Number(service.max_partner_price)}.`, `अधिकतम अनुमत कीमत ₹${Number(service.max_partner_price)} है।`]);
  }
  const visit = Number(offer.visitCharge || 0);
  if (!Number.isFinite(visit) || visit < 0 || visit > MAX_VISIT_CHARGE) out.push(['visitCharge', 'Visit charge must be between 0 and 5000.', 'विज़िट शुल्क 0 से 5000 के बीच होना चाहिए।']);
  else if (visit > 0 && isInspection(offer.pricingModel)) out.push(['visitCharge', 'For inspection and quotation the price is the visit fee. Set the visit charge to 0.', 'जाँच और कोटेशन में कीमत ही विज़िट शुल्क है। विज़िट शुल्क 0 रखें।']);
  if (offer.durationMinutes !== '' && offer.durationMinutes != null) {
    const d = Number(offer.durationMinutes);
    if (!Number.isInteger(d) || d < 5 || d > 10080) out.push(['durationMinutes', 'Duration must be between 5 minutes and 7 days.', 'समय 5 मिनट से 7 दिन के बीच होना चाहिए।']);
  }
  if (offer.experienceYears !== '' && offer.experienceYears != null) {
    const y = Number(offer.experienceYears);
    if (!Number.isInteger(y) || y < 0 || y > 70) out.push(['experienceYears', 'Experience must be between 0 and 70 years.', 'अनुभव 0 से 70 वर्ष के बीच होना चाहिए।']);
  }
  if ((offer.notes || '').length > 500) out.push(['notes', 'Notes can be at most 500 characters.', 'नोट्स अधिकतम 500 अक्षरों के हो सकते हैं।']);
  return out;
}

/** The first problem that stops the partner leaving a step, as [english, hindi], or null. */
export function stepProblem(step, draft, catalog = []) {
  switch (step) {
    case 3: {
      const name = (draft.businessName || '').trim();
      if (name.length < 3) return ['Enter your business or full name (at least 3 letters).', 'अपने व्यवसाय या पूरा नाम लिखें (कम से कम 3 अक्षर)।'];
      if (name.length > 160) return ['The business name is too long.', 'व्यवसाय का नाम बहुत लंबा है।'];
      const y = draft.yearsExperience === '' ? 0 : Number(draft.yearsExperience);
      if (!Number.isInteger(y) || y < 0 || y > 70) return ['Experience must be between 0 and 70 years.', 'अनुभव 0 से 70 वर्ष के बीच होना चाहिए।'];
      if ((draft.description || '').length > 1000) return ['Keep the description under 1000 characters.', 'विवरण 1000 अक्षरों से कम रखें।'];
      return null;
    }
    case 4:
      if (!draft.categoryIds.length) return ['Choose at least one category.', 'कम से कम एक श्रेणी चुनें।'];
      if (draft.categoryIds.length > MAX_CATEGORIES) return ['Choose at most 10 categories.', 'अधिकतम 10 श्रेणियाँ चुनें।'];
      if (!draft.categoryIds.includes(draft.primaryCategoryId)) return ['Mark one category as your main category.', 'एक श्रेणी को मुख्य श्रेणी चुनें।'];
      return null;
    case 5: {
      const available = new Set(catalog.map((s) => s.id));
      if (!draft.serviceIds.some((id) => available.has(id))) return ['Choose at least one service you offer.', 'कम से कम एक सेवा चुनें जो आप देते हैं।'];
      return null;
    }
    case 6: {
      for (const id of draft.serviceIds) {
        const service = catalog.find((s) => s.id === id);
        if (!service) continue;
        const problem = offerProblems(service, draft.offers[id] || defaultOffer(service))[0];
        if (problem) return [`${service.name}: ${problem[1]}`, `${service.name_hi || service.name}: ${problem[2]}`];
      }
      return null;
    }
    case 7: {
      if (!draft.city) return ['Choose your city.', 'अपना शहर चुनें।'];
      if ((draft.address || '').trim().length < 5) return ['Enter your shop or work address.', 'अपनी दुकान या काम का पता लिखें।'];
      const r = Number(draft.serviceRadiusKm);
      if (!Number.isFinite(r) || r < 0.5 || r > 100) return ['Coverage radius must be between 0.5 and 100 km.', 'सेवा दूरी 0.5 से 100 किमी के बीच होनी चाहिए।'];
      const open = (draft.schedule || []).filter((d) => d.opens);
      if (!open.length) return ['Open at least one day a week.', 'हफ़्ते में कम से कम एक दिन खुला रखें।'];
      if (open.some((d) => !d.closes || d.closes <= d.opens)) return ['Closing time must be after opening time.', 'बंद होने का समय खुलने के समय के बाद होना चाहिए।'];
      return null;
    }
    case 8: {
      const needs = catalog.some((s) => draft.serviceIds.includes(s.id) && s.requires_qualification);
      if (needs && !draft.qualificationDeclared) return ['Confirm that you hold the qualifications for the marked services.', 'पुष्टि करें कि चिह्नित सेवाओं के लिए आपके पास योग्यता है।'];
      if (!draft.termsAccepted) return ['Accept the Dialoo Partner Terms to continue.', 'आगे बढ़ने के लिए Dialoo पार्टनर शर्तें स्वीकार करें।'];
      return null;
    }
    default:
      return null;
  }
}

/** The first step (3-9) that still has a problem, so a resumed draft never skips past an invalid step. */
export function firstOpenStep(draft, catalog, upTo = 9) {
  for (let step = 3; step < upTo; step += 1) if (stepProblem(step, draft, catalog)) return step;
  return upTo;
}

/** The body for POST /providers/apply. Prices go to the server, which checks them again. */
export function applicationBody(draft, catalog) {
  const chosen = catalog.filter((s) => draft.serviceIds.includes(s.id));
  const offers = chosen.map((s) => {
    const o = draft.offers[s.id] || defaultOffer(s);
    const blank = (v) => v === '' || v === null || v === undefined;
    return {
      serviceId: s.id, price: Number(o.price), enabled: o.enabled !== false, pricingModel: o.pricingModel,
      visitCharge: isInspection(o.pricingModel) ? 0 : Number(o.visitCharge || 0),
      durationMinutes: blank(o.durationMinutes) ? null : Number(o.durationMinutes),
      materialsIncluded: !!o.materialsIncluded, notes: (o.notes || '').trim() || null,
      experienceYears: blank(o.experienceYears) ? null : Number(o.experienceYears),
    };
  });
  const prices = offers.filter((o) => o.enabled).map((o) => o.price).filter((p) => p > 0);
  return {
    businessName: draft.businessName.trim(), description: (draft.description || '').trim() || null,
    categoryId: draft.primaryCategoryId, categoryIds: draft.categoryIds,
    address: draft.address.trim(), city: draft.city,
    priceFrom: prices.length ? Math.min(...prices) : 0,
    yearsExperience: draft.yearsExperience === '' ? 0 : Number(draft.yearsExperience),
    serviceIds: chosen.map((s) => s.id), offers,
    emergencyAvailable: !!draft.emergencyAvailable, latitude: draft.latitude, longitude: draft.longitude,
    serviceRadiusKm: Number(draft.serviceRadiusKm),
  };
}
