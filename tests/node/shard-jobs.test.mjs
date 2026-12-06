// A zero-length worker pool used to report every session file as passed.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { test } from 'node:test';

test('an invalid shard worker count is a usage error', () => {
  for (const jobs of [[], ['0'], ['-1'], ['0.5'], ['invalid']]) {
    const r = spawnSync(process.execPath, ['tests/ci/shard.mjs', 'run', 'session', '1/8', '--jobs', ...jobs], { encoding: 'utf8' });
    assert.equal(r.status, 2);
    assert.match(r.stderr, /--jobs requires a positive integer/);
  }
});
