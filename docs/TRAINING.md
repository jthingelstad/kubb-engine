# Training

Short drills on the practice pitch that end on one reason and whose it is (since 4.1.2). The
engine holds the drills, the marking, the evidence and the words. A client draws them and
sends what the player did; it never grades. Three drills so far: Step across, Step back and
Forty-two.

A run is part of a practice session, so a match, its snapshot and its hash know nothing of
it. It is always on Park's grass with no wind and the same pieces, so scores compare. Nothing
random touches a person's throw. No level is given to a person: a drill has three steps,
`closer`, `real` and `tighter`, and the set-up moves instead.

"Training" is the word in every name. "Drill" in this engine already means a thrown kubb
(`core/drill`), the Playdate's board (`core/drills`) and practice's KUBBS switch (`setDrill`).

## For a client

`training.list {}` needs no session: `{ drills = [{ id, name, kind, throws, reason, steps =
[{ id, name, ask, of, goal, marks }] }] }`. `kind` is `call` (an answer, then a throw) or `throw`.

`new { mode = "practice", training = { id, step }, throw }` starts a run (`step` absent:
`real`). Name no scene, or `day`, on grass. Aim, `frame`, `showAt`, sliced throws, `reportThrow` and
`restorePractice` work as in open practice. `reset` starts the same drill again. `setDrill`
and `setSurface` are refused.

`need().training`, also in every view:

| Field | What it is |
| --- | --- |
| `id`, `name`, `step`, `kind`, `ask` | the drill and its question |
| `phase` | `call`: an answer is owed. `throw`: a baton is. `over`: the run is done |
| `choices` | a call's answers, left to right: `{ id, name, x, y }`, the spot in meters |
| `n`, `throws`, `batons` | batons thrown, batons in a run, what each scored |
| `score`, `of`, `goal` | points, the most there are, and the goal |
| `marks` | `{ kind, unit, value, measured?, who? }`: `par` (an average of scored games), `posted` (a player's own figure), `aim` (what a player tries for) |
| `choice` | the answer given |

`need().kind` is `throw` only while a baton is owed, else `training`. When `phase` is `over`:

| Field | What it is |
| --- | --- |
| `met` | the goal was reached, with the king standing |
| `king` | true when the king fell and ended the run |
| `call` | `{ choice, best, right }`. A right call with a missed baton is still right |
| `choices` | each also has `batons` (what it cost a Pro team), `takes` (what its first baton took) and `right` |
| `reason` | `{ id, text, who, via?, title, url, source, cites }` |
| `watch` | the answer last watched |

Two actions go through `apply`:

- `{ type = "training", act = "call", choice }` answers the call. The baton is then thrown
  from that spot, which cannot be walked from.
- `{ type = "training", act = "watch", choice }`, once a call's run is over, throws the Pro
  bot's typical baton from that answer and returns its `recording`. Nothing it does counts.
  It takes `slice` as any action does.

`reason.text` is our own sentence. Show it as ours, with the player's name and the link beside
it, never in quotation marks.

## The marking

- Step across: kubbs down with one baton.
- Step back: a point for each baton that takes its own kubb. Each baton has a pitch of its own.
- Forty-two: base kubbs down in six batons. On `tighter` only the kubb aimed at counts.
- The king ends a run and that baton scores nothing. A helicopter takes nothing, and what it
  knocked stands again.

## The evidence

`make training` plays each answer: 80 seeded turns by a Pro team with six batons, the first
one thrown from the answer's spot. It writes `training/evidence.lua`. An answer within 0.3
of a baton of the best is right. Every other must cost at least half a baton more, with 95%
intervals apart, or the drill does not ship: `tests/lua/session/test_training.lua` holds that,
and that the table was measured on these set-ups and this major.minor. The set-ups were
chosen on one set of seeds and measured on another.

**Run it again with every new major.minor**, then read the table: a drill whose answers have
come together needs a new set-up or has to go.

### What the engine says

Batons to clear (December 23, 2026, 4.1):

| Step across | Step across | Half a step | Straight behind |
| --- | --- | --- | --- |
| Closer | 1.01 ± 0.02 | 1.97 ± 0.05 | 1.86 ± 0.08 |
| Real | 1.11 ± 0.07 | 2.05 ± 0.08 | 1.85 ± 0.11 |
| Tighter (three kubbs) | 1.22 ± 0.09 | 1.81 ± 0.12 | 1.95 ± 0.13 |

Stepping to the other side does nearly as well: with the kubbs 9 and 18 cm apart, 1.21
against 1.10 lined up and 1.91 straight behind. There the baton glances off the first kubb
into the second. It is a second good answer for a reason the drill does not teach, so it is
not offered. Lining up also stops working in the engine when the second kubb stands more
than about 27 cm behind: the first no longer reaches it.

## Adding a drill

Its set-up, marking and steps go in `training/drills.lua`, its reason in
`training/reasons.lua` with entries of `docs/reference` (`make refcheck` holds them), then
`make training` for a call, `make manifest`, and a test that plays it to its end.
