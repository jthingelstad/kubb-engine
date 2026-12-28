// What the emitter cannot read off the Lua: which tables are which C struct, how big the
// arrays are, and the few functions written by hand (native/phys_hand.h).
// A field not named here is a double, and nil is a NaN with a payload of its own.
export const CAPS = { bodies: 64, contacts: 1024, slots: 40, lines: 512, warm: 64, cand: 1024, small: 72 };

export const STRUCTS = {
  Body: {
    ptr: { pw: '&Pw', crown: 'Crown', ring: 'Points', propBy: 'Body', manifoldFrame: '&Frame', isle: 'num' },
    bool: ['id', 'awake', 'everAwake', 'seated', 'toppled', 'touched', 'leftPitch', 'static', 'fixture'],
    int: ['index', 'solveGroup', 'shape', 'rimN'],
    arr: { gStamp: 'slots', gN: 'slots', gT1: 'slots', gT2: 'slots', gDig: 'slots', gBite: 'slots', gMf: 'slots', gEf: 'slots', gYf: 'slots' },
  },
  Frame: {},
  Pw: { int: ['n'], arr: { S: 'warm', F: 'warm', N: 'warm', X: 'warm', Y: 'warm', Z: 'warm' }, parr: { B: ['Body', 'warm'] } },
  Crown: { ptr: { edges: 'Lines' } },
  Rec: { bool: ['solveDig', 'impact'], elem: ['num', 84], ptr: { matrix: '&Mat' } },
  Mat: { elem: ['num', 'small'], ptr: { full: '&Lu' } },
  Lu: { elem: ['num', 'small'], arr: { pivots: 'small' } },
  World: {
    ptr: { surface: 'Surf', projectile: 'Body', lone: 'Body', shield: 'Body', law: 'Law', blast: 'Blast', special: 'Special', patches: 'View',
      firstContact: 'Note', firstHit: 'Note', shieldHit: 'Note' },
    bool: ['deadLanded', 'pitch', 'windOn', 'onContact', 'onGround'],
    int: ['n', 'steps', 'runs', 'groundSeed', 'contacts', 'awakeCount', 'bouncePasses', 'awakeHint', 'loneEpoch', 'loneStep'],
    parr: { bodies: ['Body', 'bodies'] },
  },
  Note: {},
  Law: {}, Blast: {}, Special: { ptr: { blast: 'Blast' } },
  Surf: { ptr: { texture: 'Tex', field: 'Tex' } },
  Tex: { bool: [] },
  View: {}, Prof: {},
  WTune: { bool: ['gyro'] }, BTune: {}, CTune: {},
};
// Module-level tables: their C type. `t.k`: module.name.
export const TABLES = {
  'world.tune': 'WTune', 'body.tune': 'BTune', 'collide.tune': 'CTune',
  'world.MS': 'Lu',
  'collide.GA': 'Body', 'collide.GB': 'Body',
};
// Array element types where not double, and sizes.
export const ARRAYS = {
  'collide.A': ['Body', 'contacts'], 'collide.B': ['Body', 'contacts'],
  'collide.slot': ['int', 'contacts'], 'collide.feat': ['int', 'contacts'],
  'world.REC': ['Rec', 'contacts'], 'world.BOUNCE': ['Rec', 'contacts'],
  'world.AW': ['bool', 'bodies'], 'world.EX': ['bool', 'bodies'], 'world.NXT': ['int', 'bodies'],
  'world.WK': ['int', 'bodies'], 'world.WLO': ['int', 'bodies'], 'world.WPOS': ['int', 'bodies'],
  'world.GH': ['int', 'contacts'], 'world.GE': ['int', 'contacts'], 'world.MI': ['int', 'small'], 'world.MA': ['bool', 'small'],
  'roundcontact.F': ['int', 'cand'],
  'world.first': ['int', 'bodies'], 'world.last': ['int', 'bodies'],
};
// Parameters whose type the callers alone do not settle.
export const PARAMS = {
  'roundcontact.ground': { C: 'mod:collide.C' }, 'roundcontact.pair': { C: 'mod:collide.C' },
  'world.step': { w: 'World' }, 'world.hasAwakeBody': { w: 'World' }, 'world.timeLimit': { w: 'World' }, 'world.completion': { w: 'World' }, 'world.isAtRest': { w: 'World' },
};
export const HAND = {
  'world.noteContact': 'void', 'world.contactGroups.prepare': 'int', 'world.contactGroups.solve': 'void', 'world.setOff': 'void', 'ground.stuff': ['num', 'num'],
  'world.manifoldFrame': 'void',
};

// Lua bodies last checked against native/phys_hand.h and native/phys.c.
// Update a pin only after reviewing its counterpart and testing both paths.
export const REVIEWED = {
  'world.noteContact': '4b70ea4e2d62881b2b93d567b6c4bddaa083ceb568659c6e246c1e75853f277b',
  'world.contactGroups.prepare': '14a2f27bec73a1704b7c8a0d99f8f35b0965bca39f314c51cc2538950da2cfc8',
  'world.contactGroups.solve': 'f65352770cf1757dee5dac99aab922cafb2ae1a9d25d97e0fbd70ad6592fead9',
  'world.setOff': '4eb1355cb5311b26fa4b40c2eec4edfaf1a01632a6d383d632e124050c5a9e87',
  'ground.stuff': 'e94def3b5c887563c861d396c29e9458259888decf8aa3d65a3d53959f7deb3f',
  'world.manifoldFrame': '3c551168aa0983eda86992d12d36f0cd837299caa126e7780ba397358100e9a3',
  'ground.cell': '19b4d1cb0488610b69bb142a79f3eb87da86a72163f54382f992793e71f3e4e8',
  'world.completion': 'a82bd907f04c1a7033601cf7dca87d21ab452f52f84353eb858550a2616d6ff4',
  'world.run': 'a089850a470e1f6b80a82a11871f50f5edd1972c2dec6957f3d9e4d677686a08',
  'playback.record': '24d4f71e9d3afec54961752d53f0b4b728fcc4ff925d947caf50c41ca2ca11c3',
  'playback.advance': '4cd02d97a2949f1c0265f0bef25c0752a95187604e4e8dd5f9d43d6f0e02078d',
};
