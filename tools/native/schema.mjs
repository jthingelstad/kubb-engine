// What the emitter cannot read off the Lua: which tables are which C struct, how big the
// arrays are, and the few functions written by hand (tools/native/phys_hand.h).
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
