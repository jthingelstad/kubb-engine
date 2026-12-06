// A tag with a missing vendor file must leave the complete prior release installed.
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { test } from 'node:test';

test('sync-notation installs a complete tagged set or preserves the prior one', (t) => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'kubb-notation-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const source = path.join(dir, 'source');
  const assets = path.join(source, 'site/assets');
  const vendor = path.join(dir, 'vendor');
  const git = (...args) => execFileSync('git', ['-C', source, ...args], { encoding: 'utf8' }).trim();
  const sync = (tag) => spawnSync(process.execPath, ['tools/sync-notation.mjs', source, tag, vendor], { encoding: 'utf8' });
  const readVendor = () => Object.fromEntries(fs.readdirSync(vendor).map(name => [name, fs.readFileSync(path.join(vendor, name), 'utf8')]));
  const files = ['notation-parser.js', 'canonical.js', 'kubb.js'];

  fs.mkdirSync(assets, { recursive: true });
  fs.mkdirSync(vendor);
  fs.writeFileSync(path.join(vendor, 'README.md'), 'local');
  git('init', '--quiet');
  const commit = (message) => {
    git('add', '.');
    git('-c', 'user.name=Test', '-c', 'user.email=test@example.com', '-c', 'commit.gpgSign=false', 'commit', '-qm', message);
  };
  for (const name of files) fs.writeFileSync(path.join(assets, name), name);
  commit('complete release');
  git('tag', 'complete');
  const revision = git('rev-parse', 'HEAD');
  fs.writeFileSync(path.join(assets, files[0]), 'replacement');
  fs.rmSync(path.join(assets, files[1]));
  commit('missing canonical file');
  git('tag', 'incomplete');
  fs.mkdirSync(path.join(assets, files[1]));
  fs.writeFileSync(path.join(assets, files[1], 'child'), 'a directory at the file path');
  commit('canonical path is a directory');
  git('tag', 'directory');

  const good = sync('complete');
  assert.equal(good.status, 0, good.stderr);
  const original = { ...Object.fromEntries(files.map(name => [name, name])), 'README.md': 'local', SOURCE: `complete\n${revision}\n` };
  assert.deepEqual(readVendor(), original);
  for (const tag of ['incomplete', 'directory', 'missing']) {
    assert.notEqual(sync(tag).status, 0);
    assert.deepEqual(readVendor(), original);
  }
  assert.deepEqual(fs.readdirSync(dir).sort(), ['source', 'vendor']);
});
