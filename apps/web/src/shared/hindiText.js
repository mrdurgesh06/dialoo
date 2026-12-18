// Admin catalogue editors: a Hindi translation goes stale when its English source text is changed but the Hindi is left as it was.
// Saving it unchanged would show customers the translation of the old name, so the editor drops it unless the admin confirms it still fits.
const norm = (value) => String(value ?? '').trim();

export function staleHindi(saved, draft, field) {
  if (!saved || !draft) return false;
  const hi = `${field}_hi`;
  return norm(saved[hi]) !== '' && norm(draft[field]) !== norm(saved[field]) && norm(draft[hi]) === norm(saved[hi]);
}

/** The Hindi value to send: '' (clear) for a stale translation the admin did not confirm, otherwise the edited text. */
export function hindiForSave(saved, draft, field, keep) {
  return staleHindi(saved, draft, field) && !keep ? '' : norm(draft[`${field}_hi`]);
}
