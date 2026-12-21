# modes/power

Kubb's rules, with power that rises as you play and moves to spend it on. A preview: any number
may change, and `rev` (numbers.lua) rises with it. The hooks are
[docs/MODES.md](../../docs/MODES.md)'s; the physics is `core/world.new`'s `special`.

- `numbers.lua`: what is paid (`power.pay`) and the moves (`power.moves`): name, words, price,
  limits and sizes. They are written nowhere else.
- `game.lua`: earning, buying, and what each move does to the rules. State is `g.variant`.
- `mode.lua`: the definition, what a bought move puts on its throw, the view, the end and the facts.
- `buyer.lua`: what the computer buys.
- `tools/powergames.lua` measures it. Tests: `tests/lua/test_mode_power_rules.lua`, `test_special.lua` and
  `tests/lua/session/test_mode_power.lua`; the golden is `tests/golden/modes/power.json`.

## Changing a price, a limit or a text

One edit in `numbers.lua`. Then raise `power.rev` if the mode has been released at this one, run
`make manifest` and `node tests/golden/modes.mjs --write power`, and measure:

    lua5.4 tools/powergames.lua --table 1 --level club --n 60

prints, for each move, its price, how often it is bought, and how many games a side wins that
may buy it, and nothing else, from a side that buys nothing. 30 of 60 is a move worth nothing.

## Measured (2026-12-21, engine 4.0, rev 1)

Computers on The Forge, 60 games a figure, `--seed 21`. In each cell: how often a side buys the
move a game when both shop freely, then how many games of 60 a side wins with that move alone
from one that buys nothing. Chance is about four games either way.

| Move | Price | Beginner | Club | Pro |
| --- | --- | --- | --- | --- |
| Low G's | 60 | 8.4, 29 | never bought | never bought |
| Bonus Baton | 120 | 1.1, 45 | 1.5, 45 | 1.1, 44 |
| Giant Baton | 160 | 0.6, 33 | 1.4, 27 | 1.0, 23 |
| Kubb Shield | 120 | 1.0, 42 | 0.7, 32 | 0.5, 33 |
| Boulder | 150 | 0.8, 36 | 0.4, 52 | 0.1, 43 |
| Bomb Baton | 220 | 0.8, 48 | 0.8, 48 | 0.5, 37 |
| Baton Bandit | 280 | 0.1, 43 | 0.2, 46 | 0.2, 40 |
| Heal a Kubb | 380 | 0.0, 44 | 0.2, 39 | 0.1, 41 |

| | Beginner | Club | Pro |
| --- | --- | --- | --- |
| Turns a game, nobody buying | 15.1 | 10.7 | 6.0 |
| Turns a game, both buying | 14.5 | 8.8 | 5.2 |
| Power earned a turn, both buying | 184 | 235 | 283 |
| Moves bought a turn, both buying | 1.76 | 1.17 | 1.29 |
| Wins of 60, one side buying | 41 | 51 | 48 |
| Ahead in power earned after turn 4, both buying, and won | 22 of 53 | 34 of 56 | 14 of 34 |

- Every game ended on the king. Power does not run away: the side ahead early wins about half.
- The boulder is the strongest for its price at Club, whose computer throws flat. Alone it makes
  games longer (16 turns against 11). At 300 it still won 41 of 60.
- The computer throws the giant baton as it throws any other, so it gains nothing by it; a person
  may. Low G's is for the fun of it.

## Adding a move

1. A line in `power.moves` (numbers.lua): id, name, words, kind, cost; `aim` when the buyer picks
   a kubb or a point; `perTurn` or `perGame` when it is limited; its sizes. Its id is a word a
   save may hold at once, and price and limits are held to without more code.
2. `moves.<id>` in game.lua: `buy` says what it does, `why` when it cannot be bought now,
   `targets` or `area` what may be picked. One that changes only the next throw is `arms(id)`,
   and `setup` in mode.lua then puts it on that throw. One that stands on the pitch for a turn is
   an effect (`addEffect`), and `power.shape` must know it.
3. A wish in buyer.lua, or the computer never buys it.
4. A test in test_mode_power_rules.lua, and a step in test_mode_power.lua's "every move".

## The rulings

- A move is bought on your own turn before a throw, a kubb's or a baton's, one a throw. Kubb's
  king rule stands: a bomb that topples the king early loses.
- A baton pays 10 whatever it does, an illegal one too. A baseline kubb that falls early is stood
  up again and pays nothing.
- **Low G's, Giant Baton, Bomb Baton** change the next throw (Low G's a thrown kubb too). The
  bomb's and the giant baton are off the pitch once they have been thrown.
- **Bonus Baton** once a turn: without that limit the last baton buys the next one, and a side
  that did so won 56 of 60 against one that bought nothing.
- **Baton Bandit**: their next turn has a baton fewer (never under one), your next one more.
- **Boulder** stands for the other side's next turn, in your own half, no part of it within 1 m of
  the king. A kubb that has come to its place by then stays and the boulder moves over.
- **Kubb Shield**: a standing kubb of your half, base or field, until a baton meets it or the other
  side's next turn ends. Thrown kubbs do not use it up. One at a time, as the boulder.
- **Heal a Kubb**: one of the kubbs you are about to throw in stands on your baseline instead, so
  it is bought before you throw it. Twice a game.

## The view

`need().variant` (places are in the frame `frame` names, the items'):

- `power { A, B }`, `cap`, `turnEarned`, `last { side, earned }` (the turn before, whole),
  `heals { A, B }`.
- `totals { A, B, best }`: a side's `earned`, `spent`, `moves`, `by` (how often each was bought),
  `peak` (the most it held), `bomb` (the most kubbs one bomb took), `saves` (batons its shields
  stopped); `best { side, move, felled }` the bought throw that took the most kubbs.
- `moves`: `id`, `name`, `words`, `kind`, `cost`, `aim`, `ok`, `why`, and when `ok` `targets`: for
  a kubb `[{ kubb, x, y }]` (for Heal, where it would stand), for the boulder
  `{ x0, y0, x1, y1, r, keep: [{ x, y, r }] }`, its centre in the rectangle and no nearer a `keep`
  than `keep.r + r`.
- `why`: `power`, `armed` (one bought already for this throw), `turn` (not now), `used`, `out`
  (yours is still in play), `full`, `none`, or, refusing a purchase, `target`, `own`, `king`,
  `blocked`.
- `armed`, `bought` (one is bought for this throw), `effects` (each counts in the engine turns
  `starts` to `ends`), `boulder` (its half sides, circle and distance from the king).
- `events`: `earn` (`why` is `baton`, `field`, `base`, `extra` or `lost`), `buy`, `effect`,
  `blast`, `ended`. A blast's and a shield's `t` is seconds into the recording, whose `result` has
  `blast` and `shieldHit` too.

Buying: `{ type: "variant", act: "buy", move, kubb?, x?, y?, frame? }`; x, y are in `frame`, or
the thrower's own.

## Facts

`facts(s, side)` for chips and badges: side, result, how, resigned, turns, earned, spent, peak,
moves, kinds (how many of the eight it used), boughtLowg ... boughtHeal, bombBest, shieldsHeld,
healed, kingBombed (the game ended on a bombed king, won or lost), throws, field, base, mostField,
mostBase (kubbs with one baton), vsBot (the computer's level; absent against a person).

## The scene

The Forge (`forge`) is Park's grass, with no wind. Its look and its iron set are the client's.
