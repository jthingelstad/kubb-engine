# Badges

What a player earns across their matches (engine 2.1.0, the social release; Jamie,
2026-12-08). The rules live here, in the engine, so the api and every client show the same
names and words and count the same way. Badges reward "the kubb a real player is proud of,
and the habit of playing together", and never punish a missed week.

Two modules, both in `session/` and reached through `kubbCall("badges.<name>")`:

- `session/badgefacts.lua`: a finished match's facts, each seat's, from its log played again
  as a replay plays it (`session/replay.lua`). It needs the session and the physics, so it
  cannot be in `core/`.
- `session/badges.lua`: the badges themselves, the first-Monday season rule, counting and
  what is new, and the king's adornment. Pure counting over plain tables; it sits beside the
  door that feeds it. The Playdate vendors `core/` only and stays a guest everywhere, so
  nothing here is in the core.

Neither touches a session or is read by a match: no snapshot, hash or golden match moves.
Both are pure: no `os.*`, `io.*` or `math.random`. The day a match was played is passed in.

## The calls

No session is needed, and a job in flight does not refuse them.

- `badges.verify` (3.0.5, feature `verifiedFacts`) takes the same inputs as
  `badges.facts` plus required final `snap` and optional `players`. It enforces
  name, computer and throw checks, validates a supplied start, checks the supplied
  hashes and requires the exact final snapshot (canonical or transfer form).
  Success returns the same facts. A refusal returns `ok = false` with `step` or
  `why`. The host still checks the advertised computer and level. Both calls
  make one forward pass without storing navigation snapshots.
- `badges.facts { setup | start, h0?, log, engine?, names?, checkCpu?, checkThrows?, date,
  where, series? }` -> `{ ok = true, match, seats }` or `{ ok = false, why }`. The first
  fields are a replay's (`replayLoad`, docs/SESSION.md "The score sheet and replays").
  `date` is the day the match was played, `"YYYY-MM-DD"`. `where` is `"pitch"` (a shared
  pitch) or `"device"` (a match on one device, against a bot). `series` is the pitch
  document's `series` with this game in it (`{ of, games = [ { n, win } ] }`), when the
  match was a game of a best of 3, 5 or 7. Refused, with `why`, when the date or `where`
  is missing, the log is refused or not over at its end, a hash in it differs from this
  engine's (the match was played on another engine), or a check asked for fails. Facts
  come only from a log the engine can rebuild.
- `badges.count { matches, season? }` -> `{ badges = [ { id, family, count, level?, next? } ],
  levels, adornment }`: one player's badges from their stored facts (a list of seat
  records, one a match, oldest first: Win streak reads the order). `level` is `"beginner"`, `"club"` or `"pro"` (absent before the
  first earn); `next` the count the next level takes (absent at Pro). `levels` counts every
  level earned (Beginner, Club and Pro one each) and `adornment` is its step. `season` is
  the season a badge scoped to the current season counts in (no 2.1 badge is).
- `badges.diff { before, after }` -> `{ changes = [ { id, family, name, from?, to } ],
  adornment = { from, to } }`: each badge whose level went up, in list order. `before` and
  `after` are `badges.count` results or `{ <id> = <level> }` maps. A level that went down is
  not a change: a badge someone has been shown is never taken away (the api keeps that).
- `badges.season { date }` or `{ season }` -> `{ ok, season, start, ends }`: the season a
  day falls in, and its first and last day.
- `badges.adornment { levels }` -> `{ step }`: 0 to 3.
- `badges.list {}` -> `{ badges = [ { id, family, name, words, levels = { beginner, club, pro
  }, season? } ], families, familyNames, levels, levelNames, adornments }`.

## The facts

`match`: `date`, `season`, `where`, `scene`, `surface`, `winner` (`"A"` or `"B"`),
`how` (the rules' words: `"king"`, `"king toppled early"`, `"resigned"` and the rest),
`turns`, `people = { A, B }` (person seats), `full` (six people a side), `bots = [ { side,
level } ]`, `score = { A = { base, field }, B }` (kubbs each side knocked down), and with a
`series` given, `series = { of, winner?, decidedNow }`.

Each of `seats` (one a player, Team A's in order, then Team B's) is a flat record, what the
api keeps for a signed-in seat. It carries the match's `date`, `season`, `where`,
`scene`, `surface`, `full`, `turns` and `how`, and the seat's own:

| Field | What |
| --- | --- |
| `side`, `seat`, `name`, `key` | where the player sat, their name and the key the setup gave them |
| `bot`, `level` | a bot (a computer seat, or a side the bot plays whole) and its level |
| `result`, `resigned` | `"won"` or `"lost"`; their team resigned |
| `throws` | batons thrown (not the X a game's end leaves) |
| `field`, `base` | field and baseline kubbs their batons knocked down |
| `fieldPerThrow` | `[n1, n2, n3, ...]`: how many throws took exactly 1, 2, 3 ... field kubbs |
| `doubles`, `triples` | throws that took exactly two field kubbs, and three or more |
| `firstBase` | theirs was the match's first baseline kubb |
| `king` | they threw the king down to win |
| `cleanTurns` | turns they threw in that got every kubb down with batons to spare (a king shot came in the turn) |
| `tightDrills` | turns whose inkast left a kubb they threw in touching another thrown in that turn, as the batons began |
| `behind`, `comeback` | the most baseline kubbs their team was behind; won after being three behind |
| `vsBot` | the strongest bot on the other team, if any |
| `seriesOf`, `seriesWon` | with a series: its length, and this game won it for them |

What the facts cannot say comes from the api, which writes these beside them before it
keeps a record: `pitch` (the pitch's code), `host` (this player started the match),
`countries` (each signed-in player's country in the match), `accounts` (distinct
signed-in accounts seated) and `opponents` (the signed-in accounts on the other team).
Together badges count accounts, not members, so one person in six tabs is still one.

**Tight drill** is measured from the pieces, not the sheet: as a turn's batons begin, the
kubbs thrown in that turn and standing in the half, each footprint grown by half a
centimetre all round (`badgefacts.TOUCH`, 1 cm: a gap of up to 1 cm across faces, a little
more corner to corner). A punishment kubb the defender stood next to the group would count
too; nobody places one there, so it is left so. The engine's raising stands each kubb on
the end that puts it furthest from its neighbours (docs/reference/PLAY.md, "Raising"), so
touching kubbs after the raise are rare: in six seeded matches against itself (seeds 1 to 6, one a side, raising by the engine) the Pro bot's
closest pair was under 8 cm apart (centre to centre, 7 cm kubbs) in 2 of 59 inkasts.

## The rules of counting

- A bot's seat earns nothing. (2.1.0's facts carried `kid` for a Kid match, which earned
  nothing; Kid mode left the engine in 2.1.1, and facts stored with `kid: true` still count
  for nothing.)
- A match on one device (`where = "device"`) earns Throws and Matches only: it is the
  easiest to fake, because only one client saw it.
- Practice is not a match and never reaches here.
- A badge with a `season` counts only that season's matches: `"current"` the season
  `badges.count` names, or a fixed `"yyyy-mm"`. No 2.1 badge has one; the format is there so
  seasons need no migration.

## Seasons

A season starts on the first Monday of a month and is named for that month; the days
before a month's first Monday belong to the previous month's season (Jamie, 2026-12-08:
"Seasons reset on the first Monday of each month"). December 2026's season runs from
Monday 2026-12-07 to Sunday 2027-01-03. Every record carries its `season`, so seasons can
start in a later release with history in place.

## The king's adornment

Every level earned counts one (Jamie, 2026-12-08, option c). The steps are at 10, 30 and 60
levels: 1 a band on the crown, 2 a cape, 3 a golden crown (the art is Jamie's to approve).
A guest's king and a bot's are never adorned (the clients' rule). There are 21 badges, so
63 levels in all: the golden crown takes nearly every badge at Pro. See "For Jamie".

## The badges

Levels are the counts each level takes. A Beginner level is the first earn wherever the
badge's own words do not set a count. The basis says where Club and Pro come from:

- **play reference**: docs/reference/PLAY.md's table by level ("The three levels"). Its
  rates are per baton or per turn; the badge's count is that rate over a run of matches,
  and **the run is an estimate**: Club is about 10 matches at club rates, Pro about 25 at
  pro rates. A field team throws about 15 to 25 field batons a match at club (4 to 7 turns,
  about 3.5 field batons a turn: "2.5 to 2.7 batons left for the baseline") and 10 to 17 at
  pro.
- **estimate**: nobody has measured it. Jamie, please review these.

| Badge | Family | Words | Beginner | Club | Pro | Basis |
| --- | --- | --- | --- | --- | --- | --- |
| Double | Throws | Two field kubbs with one baton. | 1 | 20 | 75 | play reference: field batons that take two, 8-13% club, 17-23% pro, about 2 and 3 a match |
| Triple | Throws | Three or more field kubbs with one baton. | 1 | 10 | 50 | play reference: three or more, 3-7% club, 12-18% pro, about 1 and 2 a match |
| First baseline kubb | Throws | The first baseline kubb of the match. | 1 | 10 | 40 | estimate (at most one a match; base kubb from 8 m 19-27% club, 39-48% pro) |
| Eight metres | Throws | A baseline kubb down. | 1 | 25 | 120 | play reference: opening six batons take 0.9-1.4 base kubbs at club, 2.1-2.7 at pro, and more later |
| King's end | Throws | Win the match on the king. | 1 | 10 | 50 | estimate (about one king shot a game; king 62-75% club, 84-96% pro) |
| Clean turn | Throws | Every kubb down with batons to spare. | 1 | 10 | 50 | estimate (turns that clear 68-80% club, 87-94% pro; reaching the king is rarer) |
| Tight drill | Throws | Throw in kubbs that end up touching. | 1 | 5 | 20 | estimate (owner: a pro gets "6-7 kubbs all touching"; rare after the raise, above) |
| Played | Matches | Play a match to its end. | 1 | 25 | 150 | estimate |
| Winner | Matches | Win a match. | 1 | 10 | 50 | estimate |
| Comeback | Matches | Win after trailing by three baseline kubbs. | 1 | 5 | 20 | estimate |
| Win streak | Matches | Win matches in a row. | 3 | 5 | 10 | the canvas's 3, 5 and 10 (Jamie, 2026-12-09) |
| Beat the Pro bot | Matches | Win a match against the Pro bot. | 1 | 5 | 25 | estimate |
| Full pitch | Together | Play six on six. | 1 | 5 | 25 | estimate; twelve signed-in accounts seated |
| Regular | Together | Play 10 games on one pitch. | 10 | 30 | 100 | the plan's 10, then estimate |
| Three countries | Together | Play with people from three countries. | 1 | 5 | 20 | estimate |
| Host | Together | Start 10 games. | 10 | 50 | 200 | the plan's 10, then estimate |
| Rivals | Together | Play 20 games against one player. | 20 | 50 | 150 | the plan's 20, then estimate |
| Kubb night | Rhythm and range | A game on the same pitch in 4 of any 6 weeks. | 1 | 10 | 40 | the plan's rule; the count is weeks that close a 4-of-6 run on one pitch; estimate |
| All nine scenes | Rhythm and range | Play a match in every scene. | 3 | 6 | 9 | the scenes (core/scenes) |
| Every surface | Rhythm and range | Play on every surface. | 2 | 4 | 6 | the surfaces (core/scenes) |
| A year of kubb | Rhythm and range | Play in twelve seasons. | 3 | 6 | 12 | twelve seasons, not in a row |

What each counts: Double, Triple, Eight metres, Clean turn and Tight drill add up their
field; First baseline kubb, King's end, Played, Winner, Comeback, Beat the Pro
bot, Full pitch, Three countries and Host count the matches they hold for; Regular is the
most matches on one pitch, Rivals the most against one opponent (once a match), All nine
scenes, Every surface and A year of kubb the different scenes, surfaces and seasons, and
Kubb night the most weeks on one pitch that close a run of 4 in 6 (Monday to Sunday). A
missed week takes nothing away. Win streak is the most matches won in a row, in the order
`badges.count` is given them (oldest first; the api sorts by when it kept each record): a
loss ends a run, a resign is a loss, and a match with no result neither adds nor breaks.
Played alone excludes both sides when the match ended by resignation (`how` is
`resigned`). A record without `how` still counts by its result.
It replaced Best of five in 2.1.2, when the apps dropped the Games setting (Jamie,
2026-12-09: "Remove the games setting, replace it with win streaks").

## For Jamie

- Every estimate in the table.
- The plan's "First win" is **Winner** here, so its levels read "Winner, Club" rather than
  "First win, Club". **Played** and **Eight metres** are not in the plan's examples: they
  were added so the 60-level golden crown can be reached at all (19 badges give at most
  57). Even with 21 the golden crown takes almost every badge at Pro; more badges, or a
  lower third step, would make it reachable.
- Full pitch needs twelve signed-in accounts seated, by the plan's rule that Together
  counts accounts. Guests on a full pitch keep it from counting.
- Tight drill is rare in the engine's own play (above); its counts are low for that.

## Tests

`tests/lua/session/test_badges.lua` (desktop): the season rule over four years of days, the
adornment, the list, counting with bots, 2.1.0's Kid facts and device matches, the api's fields, kubb
nights, Win streak, a season-scoped badge, `diff`, touching footprints, and the facts of a person
against the Pro bot against the sheet's own statistics (`core/history`), with the refusals,
a series' deciding game and the Kid computer read as club. `tests/node/badges.test.mjs` (wasmoon, the
reference platform): a match played through the session's calls gives the same facts text
in two Lua states, in agreement with the match, counted; and the calls through the door.
