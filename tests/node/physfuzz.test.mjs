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

test('rounded ground contacts dissipate energy and settle', () => {
  // Keep the original single-step regressions and exercise the development
  // ground substeps. The final case guards a baton resting almost
  // parallel to a rounded face. Losing one support woke it repeatedly.
  for (const [surface, id, substeps = 0, patch = 0] of [
    ['grass', '1:297'], ['grass', '1:126'], ['sand', '1:157'],
    ['snow', '1:9'], ['sand', '9237:39'],
    ['sand', '1:17', 1], ['sand', '9237:335', 1], ['snow', '1:48', 1],
    ['grass', '9237:61', 1, 1],
  ]) {
    const out = fuzz('--repro', id, '--surface', surface,
      '--only', 'energy,penetration,rest,finite',
      '--set', 'body.rounded=1', '--set', 'world.contactOnPressure=1',
      '--set', 'world.groundDisk=1', '--set', 'world.warmClosing=1', '--set', 'world.releaseDig=1',
      '--set', 'world.groundSub=' + substeps,
      '--set', 'world.contactFrame=' + patch, '--set', 'world.supportPatch=' + patch);
    assert.match(out, /checks: all pass/, surface + ' ' + id + '\n' + out);
  }
});
