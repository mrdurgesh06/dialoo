import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

// The active Flutter app sits either inside the repository (apps/Dialoo_App, archive layout) or beside it
// (../Dialoo_App, the standalone working layout). DIALOO_FLUTTER_APP overrides both.
const strings = 'lib/core/localization/strings.dart';
const candidates = [
  process.env.DIALOO_FLUTTER_APP && join(process.env.DIALOO_FLUTTER_APP, strings),
  fileURLToPath(new URL(`../../Dialoo_App/${strings}`, import.meta.url)),
  fileURLToPath(new URL(`../../../../Dialoo_App/${strings}`, import.meta.url)),
].filter(Boolean);
const located = candidates.find((path) => existsSync(path));
if (!located) throw new Error(`Flutter strings.dart not found; set DIALOO_FLUTTER_APP. Tried: ${candidates.join(', ')}`);
const source = readFileSync(located, 'utf8');
const bundles = [...source.matchAll(/static const Map<String, String> _(en|hi) = \{([\s\S]*?)^  \};/gm)];

test('Flutter English and Hindi localization maps have the same unique keys', () => {
  assert.equal(bundles.length, 2);
  const keys = bundles.map(([, , body]) =>
    [...body.matchAll(/^\s*'([^']+)':/gm)].map((match) => match[1]).sort());
  assert.ok(keys[0].length > 400);
  assert.equal(new Set(keys[0]).size, keys[0].length);
  assert.equal(new Set(keys[1]).size, keys[1].length);
  assert.deepEqual(keys[0], keys[1]);
});
