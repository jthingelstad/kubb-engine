import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createEngine } from './wasm.mjs';

async function trial() {
  const e = await createEngine();
  e.call('useTune', { name: 'pointer' });
  e.call('new', {
    mode: 'match', scene: 'beach', seed: 77,
    start: { year: 2026, month: 11, day: 30, hour: 12, min: 0 },
  });
  const start = e.text('snapshot');
  e.lua.global.set('plainStart', start);
  // Add a long sheet to the serialized fixture. The live board, teams and
  // canonical starting snapshot above still come from session.new.
  const long = await e.lua.doString(`
    local d = tw.web.json.decode(plainStart)
    local turns = d.save.game.sheet.turns
    for n = 1, 180 do
      local side = n % 2 == 1 and "A" or "B"
      local pid = d.save.game.teams[side].players[1].id
      local t = { n = n, side = side, inkast = {}, inkastOrder = {}, notes = {}, batons = {} }
      for j = 1, 6 do
        t.batons[j] = { player = pid, token = "F",
          at = {{ x = n / 153 - 1, y = j / 17 + 3 }} }
      end
      turns[n] = t
    end
    return tw.web.json.encode(d)
  `);
  return { e, start, long };
}

test('large live snapshots keep the exact canonical bytes and normal previews', async () => {
  const { e, start, long } = await trial();
  try {
    assert.ok(e.call('engineVersion').features.includes('snapshotTransfer'));
    assert.equal(e.call('snapshotTransfer').snap, start);
    assert.equal(e.call('snapshotExpand', { snap: start }).snap, start);
    assert.ok(Buffer.byteLength(long) > 64 * 1024);
    const { snap } = e.call('snapshotTransfer', { snap: long });
    const preview = JSON.parse(snap);
    const canonical = JSON.parse(long);
    assert.match(preview.save.game.sheet, /^k1:[A-Za-z0-9_-]+$/);
    preview.save.game.sheet = canonical.save.game.sheet;
    assert.deepEqual(preview, canonical);
    assert.ok(Buffer.byteLength(snap) <= 64 * 1024);
    assert.ok(Buffer.byteLength(JSON.stringify({ t: 'act', snap })) < 128 * 1024);
    assert.equal(e.call('snapshotExpand', { snap }).snap, long);
    assert.equal(e.call('snapshotTransfer', { snap }).snap, snap);
    assert.equal(e.call('names.check', { snap }).allowed, true);
    e.call('restore', { snap, names: 'check', strict: true });
    assert.equal(e.text('snapshot'), long);
    assert.deepEqual(e.call('snapshotWithHash'), { snap: long, ...e.call('hash') });
    assert.equal(e.call('snapshotTransfer').snap, snap);
    const { hash } = e.call('hash');
    e.call('restore', { snap: long, names: 'check', strict: true });
    assert.equal(e.call('hash').hash, hash);
  } finally { e.lua.global.close(); }
});

test('transfer expansion preserves escaped text and still checks names and shape', async () => {
  const { e, long } = await trial();
  try {
    e.lua.global.set('longSnapshot', long);
    const edited = await e.lua.doString(`
      local d = tw.web.json.decode(longSnapshot)
      d.save.game.sheet.turns[1].notes[1] = [===[É } "sheet":{ " backslash \\ ]===]
      return tw.web.json.encode(d)
    `);
    const { snap } = e.call('snapshotTransfer', { snap: edited });
    assert.match(JSON.parse(snap).save.game.sheet, /^k1:/);
    assert.equal(e.call('snapshotExpand', { snap }).snap, edited);
    assert.equal(e.call('names.check', { snap }).allowed, false);
    assert.equal(e.call('names.check', { snap: JSON.parse(snap) }).allowed, false);
    assert.throws(() => e.call('restore', { snap, names: 'check', strict: true }), /restore/);
    const badShape = JSON.parse(snap);
    badShape.unexpected = true;
    assert.throws(() => e.call('restore', { snap: badShape, strict: true }), /restore/);
    const malformed = JSON.parse(snap);
    malformed.save.game.sheet = 'k1:__';
    assert.throws(() => e.call('snapshotExpand', { snap: JSON.stringify(malformed) }), /invalid compact score sheet/);
    assert.throws(() => e.call('restore', { snap: malformed, strict: true }), /invalid compact score sheet/);
    const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
    const encode = (n) => alphabet[n >> 6] + alphabet[n & 63];
    // Each new dictionary word is one byte longer than the last. Expansion
    // must stop at the bound before treating this as JSON.
    malformed.save.game.sheet = 'k1:' + encode(97) +
      Array.from({ length: 750 }, (_, i) => encode(256 + i)).join('');
    assert.throws(() => e.call('snapshotExpand', { snap: JSON.stringify(malformed) }), /expanded score sheet is too large/);
  } finally { e.lua.global.close(); }
});
