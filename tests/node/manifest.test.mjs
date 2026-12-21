// The release gate in the manifest check (tools/manifest.mjs releaseNotes): a version above the
// newest release the base contains needs a `## X.Y.Z` section in CHANGELOG.md and in
// docs/CLIENTS.md. Stand-in files here; the real ones are checked by `make manifest-check`.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { releaseNotes } from '../../tools/manifest.mjs';

const files = (changelog, clients) => (f) => ({ 'CHANGELOG.md': changelog, 'docs/CLIENTS.md': clients })[f];
const CHANGELOG = '# Changelog\n\n## 3.3.1 (2026-12-21)\n\n- **Throws** as 3.3.0\n\n## 3.3.0 (2026-12-20)\n';
const CLIENTS = '# Clients\n\n## Taking the newest release (v3.3.1)\n\n## 3.3.1\n\nA patch.\n\n## 3.3.0\n';

test('a version above the release needs both sections', () => {
  assert.deepEqual(releaseNotes('3.3.1', '3.3.0', files(CHANGELOG, CLIENTS)), []);
  const noLog = releaseNotes('3.3.2', '3.3.1', files(CHANGELOG, CLIENTS));
  assert.equal(noLog.length, 2);
  assert.match(noLog[0], /CHANGELOG\.md has no "## 3\.3\.2 \(date\)" section/);
  assert.match(noLog[1], /docs\/CLIENTS\.md has no "## 3\.3\.2" section/);
  assert.match(releaseNotes('3.3.1', '3.3.0', files(CHANGELOG, '## 3.3.0\n'))[0], /CLIENTS/);
  assert.match(releaseNotes('3.3.1', '3.3.0', files('## 3.3.10 (x)\n', CLIENTS))[0], /CHANGELOG/, 'not a prefix of another version');
});

test('no newer version, or no release to compare with: nothing required', () => {
  assert.deepEqual(releaseNotes('3.3.0', '3.3.0', files('', '')), []);
  assert.deepEqual(releaseNotes('3.2.9', '3.3.0', files('', '')), []);
  assert.deepEqual(releaseNotes('3.3.1', null, files('', '')), []);
});
