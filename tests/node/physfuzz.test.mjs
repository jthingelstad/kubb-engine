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

test('separating contacts do not inject energy into the rounded blocks', () => {
  // The snow case catches a cached pressure impulse applied as the baton
  // leaves the King. The grass and sand cases cover wake cycles and energy.
  for (const [surface, n] of [['grass', 297], ['grass', 126], ['sand', 157], ['snow', 9]]) {
    const out = fuzz('--repro', '1:' + n, '--surface', surface,
      '--only', 'energy,penetration,rest,finite',
      '--set', 'body.rounded=1', '--set', 'world.contactOnPressure=1',
      '--set', 'world.groundDisk=1', '--set', 'world.warmClosing=1');
    assert.match(out, /checks: all pass/, surface + ' 1:' + n + '\n' + out);
  }
});
