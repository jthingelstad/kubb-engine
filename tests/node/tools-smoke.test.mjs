// Every tool docs/AGENT-REFERENCE.md names has a smoke run (tests/ci/tools-smoke.mjs) or a
// check that runs it already; the runs themselves are CI's `tools` job (make tools-smoke).
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { namedTools, uncovered } from '../ci/tools-smoke.mjs';

test('every tool the reference names is run by the smoke runs or by another check', () => {
  const names = namedTools(fs.readFileSync('docs/AGENT-REFERENCE.md', 'utf8'));
  assert.ok(names.length > 15, `only ${names.length} tools named`);
  assert.deepEqual(uncovered(names), []);
});

test('a tool the reference names and nothing runs is reported', () => {
  const names = namedTools('`meterprobe` and tools/nosuchtool.lua');
  assert.deepEqual(uncovered(names), ['nosuchtool']);
});
