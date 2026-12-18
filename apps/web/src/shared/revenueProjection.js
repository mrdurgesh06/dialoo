// Illustrative UTC dates for an inactive proposal. This function never schedules work.
export function revenueProjection(row) {
  if (!row.proposed_effective_from) return null;
  const start = Date.parse(row.proposed_effective_from + (row.proposed_effective_from.endsWith('Z') ? '' : 'Z'));
  if (!Number.isFinite(start)) return null;
  const day = 86_400_000;
  const expires = start + row.validity_days * day;
  const date = (value) => new Date(value).toISOString().slice(0, 10);
  return {
    expiry: date(expires),
    graceEnds: date(expires + row.grace_days * day),
    reminder: row.reminder_days > 0 ? date(expires - row.reminder_days * day) : null,
    renewal: row.renewal_enabled ? date(expires) : null,
  };
}

// Simulates one inactive proposal at a caller-supplied instant. It has no payment or delivery side effects.
export function evaluateRevenueDraft(row, now) {
  if (!Number.isFinite(now)) return null;
  if (!row.proposed_effective_from) return { phase: 'UNSCHEDULED' };
  const timestamp = row.proposed_effective_from;
  const start = Date.parse(/(?:Z|[+-]\d{2}:\d{2})$/i.test(timestamp) ? timestamp : timestamp + 'Z');
  const validity = Number(row.validity_days);
  const grace = Number(row.grace_days);
  const lead = Number(row.reminder_days);
  if (!Number.isFinite(start) || !Number.isInteger(validity) || validity < 1 ||
      !Number.isInteger(grace) || grace < 0 || !Number.isInteger(lead) || lead < 0 || lead > validity) return null;
  const day = 86_400_000;
  const expiry = start + validity * day;
  const graceEnds = expiry + grace * day;
  const phase = now < start ? 'SCHEDULED' : now < expiry ? 'VALID' : now < graceEnds ? 'GRACE' : 'EXPIRED';
  const paidProposal = row.mode === 'SUBSCRIPTION_ONLY' || row.mode === 'HYBRID';
  return {
    phase,
    reminderEligible: paidProposal && phase === 'VALID' && lead > 0 && now >= expiry - lead * day,
    renewalEligible: paidProposal && row.renewal_enabled === true && (phase === 'VALID' || phase === 'GRACE'),
  };
}
