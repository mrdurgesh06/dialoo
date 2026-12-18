import test from 'node:test';
import assert from 'node:assert/strict';
import { hindiForSave, staleHindi } from '../src/shared/hindiText.js';

const saved = { name: 'Fan repair', name_hi: 'पंखा मरम्मत' };

test('unchanged English keeps the saved Hindi', () => {
  assert.equal(staleHindi(saved, { ...saved, name: ' Fan repair ' }, 'name'), false);
  assert.equal(hindiForSave(saved, { ...saved }, 'name', false), 'पंखा मरम्मत');
});

test('a rename with untouched Hindi drops the old translation unless the admin keeps it', () => {
  const draft = { ...saved, name: 'Ceiling fan installation' };
  assert.equal(staleHindi(saved, draft, 'name'), true);
  assert.equal(hindiForSave(saved, draft, 'name', false), '');
  assert.equal(hindiForSave(saved, draft, 'name', true), 'पंखा मरम्मत');
});

test('a rename with new Hindi saves the new Hindi; blank clears; new rows are never stale', () => {
  assert.equal(hindiForSave(saved, { name: 'Ceiling fan', name_hi: ' छत का पंखा ' }, 'name', false), 'छत का पंखा');
  assert.equal(hindiForSave(saved, { name: 'Fan repair', name_hi: '  ' }, 'name', false), '');
  assert.equal(staleHindi(null, { name: 'New', name_hi: 'नया' }, 'name'), false);
  assert.equal(staleHindi({ name: 'Old', name_hi: null }, { name: 'New', name_hi: '' }, 'name'), false);
});
