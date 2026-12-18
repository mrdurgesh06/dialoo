const CATEGORY_FIELDS = ['id', 'name', 'name_hi', 'slug', 'icon', 'description', 'description_hi', 'is_featured'];
const SERVICE_FIELDS = ['id', 'name', 'name_hi', 'slug', 'description', 'description_hi', 'duration_minutes'];

export function offlineCatalogPolicy(path) {
  if (path === '/categories') return CATEGORY_FIELDS;
  if (/^\/categories\/[a-z0-9-]+\/services$/i.test(path)) return SERVICE_FIELDS;
  return null;
}

export function offlineCatalogRows(rows, fields) {
  if (!Array.isArray(rows)) return null;
  return rows.slice(0, 250).filter((row) => row && typeof row === 'object')
    .map((row) => Object.fromEntries(fields.filter((field) => Object.hasOwn(row, field))
      .map((field) => [field, row[field]])));
}

export function readOfflineCatalog(value, now = Date.now()) {
  if (!Array.isArray(value?.data) || !Number.isFinite(value?.t)) return null;
  const age = now - value.t;
  return age >= 0 && age <= 24 * 60 * 60 * 1000 ? value.data : null;
}
