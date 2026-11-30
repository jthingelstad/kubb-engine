import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';

function fuzz(...args) {
  return execFileSync(process.env.LUA || 'lua5.4', ['tools/physfuzz.lua', ...args], { encoding: 'utf8' });
}

test('a layout with awake bodies at the deadline is skipped', () => {
  const out = fuzz('--core', '--repro', '1:160', '--set', 'world.sleepTime=20');
  assert.match(out, /layout did not settle; nothing thrown/);
});

test('fuzz replay commands and case provenance carry the active pieces', () => {
  for (const flag of ['--faithful', '--pieces', '--core']) {
    const args = flag === '--faithful' ? [] : [flag];
    // Force a finding on the first throw in each mode.
    const out = fuzz(...args, '--n', '1', '--only', 'finite', '--set', 'check.spinMax=0');
    const command = out.match(/(lua5\.4 tools\/physfuzz\.lua [^\n#]+?) +#/)[1];
    const replayArgs = command.split(' ').slice(2);
    assert.ok(replayArgs.includes(flag), command);
    const pinned = fuzz(...replayArgs, '--case');
    assert.ok(pinned.split('\n')[0].includes(command), pinned);
  }
});
