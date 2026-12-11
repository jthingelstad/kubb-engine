# Generated and typed names

Plan of 2026-11-21, with its first part built (and, in 2.1, themes, the reels, bots and
pitch names: section 12): `core/namewords.lua` (the words),
`core/namegen.lua` (names from them), `tools/names.lua` and `tests/names/` (every name,
reviewed), `tests/lua/test_namegen.lua`; and the session door, `kubbCall("names.<name>")`
(`session/names.lua`, docs/SESSION.md "Names"). The web and the iPhone call it, the
Playdate uses `core/namegen`, and the pitch server checks names; the engine's pitch
reducers still take typed names (section 8).

## 1. Why

A player types a name today, and it goes further than the device:

- to everyone in an online pitch, and into its replay, which anyone with the link can
  watch for a year;
- onto a highlight reel, a public video, and the pitch card image a shared link shows;
- into the games bucket, every document version kept.

So the iPhone's App Store answers say *"User-generated content: Yes. Players choose
display names visible to others."* Typed text needs a filter, and a filter is a losing
game: a list of bad words never ends, and a clever spelling gets past it.

The other way is to have nothing typed. **Every player and team gets a name made from
words we chose**, the player picks among them, and nothing else is a name. Then the word
lists *are* the content policy, and they are short enough to read in full.

## 2. Where it comes from

The Planet Kubb Name Generator (2012, `Planet-Kubb/pk-name-generator`) made goofy team names
as an adjective and a noun: "Jolly Inkubbator". Two text files and five lines of PHP; only
English was ever filled in. Its domain no longer answers.

This keeps its idea and its voice, not its list. The 19 adjectives it opened with are the
first entries of `adjectives` here ("Nice" and "Relieved" stayed behind). Its 1,004 nouns
were dictionary words with "cub", "sub", "pub" or "wood" swapped for "kubb": most of them
read as noise ("Kubbsidization"), and some are crude ("Kubbcock", "Suckubbus"). A dozen
of its compound woods were good, and they are here as team nouns (Driftkubbs, Ironkubbs,
Pinekubbs).

There is nothing to connect to: no service, no data beyond the two lists. The old repo
was archived on 2026-11-21, and its README points here.

## 3. The shapes

| Kind   | Shape                  | Example          | Names |
| ------ | ---------------------- | ---------------- | ----: |
| player | `<adjective> <wood>`   | Mighty Maple     | 5,612 |
| team   | `<adjective> <noun>`   | Wobbly Towers    | 7,729 |
| team   | `<wood> <noun>`        | Birch Batons     | 2,866 |
| team   | `The <noun>`           | The Lumberjacks  |    80 |

The counts are the whole lists since 2.1.0, classic and themed words (section 12); the
classic words alone, which `roll` draws, make 4,133, 4,730, 1,742 and 58.

At most 16 characters (`namegen.max`), the pitch's and the reel's limit. A pairing that is
longer is not a name, and the picker skips it. So is a pair in `namewords.never`
(section 5), and a name whose second word begins with its first ("Pine Pinecones").

Why these shapes:

- **Trees for players.** Real kubb teams use "kubb" in about four names of ten, then Nordic
  and regional words. Real tree names are almost unused, so trees are our own lane, and
  they fit a game called Throwing Wood. A player is a tree with a temperament.
- **Alliteration for players, as a lean, not a rule.** A rolled player name tries for one
  letter first (`tune.alliterate`, 60%): Wonky Willow, Lucky Larch. People pick names
  with repeated sounds more often, most of all names said aloud, and too much
  repetition backfires (section 11).
- **Never a number.** Xbox's suggested gamertags padded names with digits and were
  mocked for it. Two players with one name are sorted out in the lobby (section 8).
- **Kubb words for teams.** The pieces and the plays (Batons, Kings, Eights, Towers,
  Helicopters), the woods and the woodshed (Lumberjacks, Splinters), the backyard
  (Lawnmowers, Hammocks), the north the game comes from (Trolls, Longboats,
  Kanelbullar), and the best of 2012's blends (Kubbsters, Kubblets).
- **"The ___" is rare on purpose.** It has 58 classic names, so `roll` draws it one time in ten,
  or a lobby would see the same one twice.

Real names are a little longer: a median of 12 characters, with a tenth over 19. 16 keeps
every surface that shows a name as it is.

## 4. The engine's part

`core/namegen` is pure like the rest of the core: no `math.random`. A client passes its
own draw.

| Call                              | What it does                                                                                                       |
| --------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| `namegen.roll(kind, rand, keep?)` | A name and its parts, from the classic words alone (section 7). `rand(n)` gives 1..n. `keep` holds locked slots, `{ shape = "adj", nil, "Lumberjacks" }`; open slots draw from the words that still fit. |
| `namegen.step(kind, parts, i, d)` | The next word in slot `i` (d = 1 or -1) that fits: a slot picker, a crank.                                          |
| `namegen.parse(kind, text)`       | The parts, or nil when the text is not a name of that kind. Exact: one space, the words' own capitals.              |
| `namegen.valid(kind, text)`       | `parse(...) ~= nil`: the check.                                                                                    |
| `namegen.make(kind, parts)`       | The text for parts, or nil and why (`kind`, `shape`, `word`, `long`, `never`, `repeat`).                                             |
| `namegen.all(kind)`               | Every name (whole lists since 2.1), sorted: for tools and tests, not for a Playdate at play.                                               |
| `namegen.spin(kind, rand, parts?, lock?, opts?)` | 2.1: a turn of the builder's reels from the whole lists (section 12): `lock` holds 1-based slots, the rest change; `opts.theme`, `opts.surprise`. |
| `namegen.words(list)`, `namegen.themes()`, `namegen.themesOf(list, w)`, `namegen.isClassic(list, w)` | 2.1: a list whole (classic then themed words), the themes, a word's themes, whether a word is classic. |
| `namegen.extend(add, never)`      | A host's extra words, `{ adjectives, woods, teams }` and never names, taken by `make` and `parse` only (section 6, "Words from the host"); `nil` goes back to the bundled lists. True and the counts, or nil and why with nothing changed. |

The web and the iPhone reach these through the session's door (docs/SESSION.md "Names"):
`names.roll` (a seed in place of `rand`: the engine draws from `plan.rng(seed)`),
`names.step`, `names.choices` (every word a slot can take), `names.make`, `names.valid`
(which also marks the engine's own default names), `names.words` (the lists, shapes and
rules, hashed, for a check outside Lua) and `names.all`. Slots there are 0-based and parts
are `{ shape, words: [...] }`.
**A name is its text, never an index.** Records, pitches and game files hold "Mighty
Maple". Adding a word changes no name anyone has. Toontown sent the server four list
indices instead, so it could only accept a name its lists made. `parse` gives the same
guarantee from the text, and text keeps game files readable, survives a list
reordered, and needs no id table kept in step across clients. The game file id is
`notation.baseId` as for any name (`mighty_maple`), and `assignIds` adds `_b` to the
second of two players with the same name, as it does now.

## 5. Safety

The lists are the policy, so the rules for a word come first. It is:

- friendly at any age, in American and British English (no "tossers", "randy", "spunky"),
  and said aloud ("Knotty", "Bad Ash");
- not about bodies, peoples, faiths, health or ability (no "chubby", "crazy", "savage");
- not violence, drink or drugs (no "killers", "sharpshooters", "sixpack");
- nobody else's (no franchises or brands; real teams love "Kubbra Kai" and "R Kubb D2");
- **safe beside every word it can meet**, which is the hard part. "Hard" is a fine word,
  and "Morning" is a fine word.

Four checks hold the line:

1. **Every name is committed.** `make names` writes `tests/names/player.txt` and
   `team.txt`, and `make names-check` (in `make test`) fails when they are stale. A pull
   request that adds one word shows every name it makes, and a person reads them.
2. **A blocklist under the lists.** `tests/names/blocklist.txt` holds whole words, whole
   phrases ("morning wood", "pitch slap") and **runs**: fragments looked for in the name
   with its spaces taken out, so a word hidden across the join is caught. No name may
   hold one (`test_namegen`).
3. **Pairs that never are.** `namewords.never` lists whole names `namegen` refuses
   though each word is fine: "Salty Walnut" (a nut joke), "Holly Rollers" (a jibe at a
   faith), "Royal Oak" (a brand), "Dashing Ash" (runs into "gash"). Then one bad
   partner does not cost a good word. A test checks each pair is one the lists could
   make, so the list never fills with dead entries.
4. **A full read before release.** Someone who did not write the lists reads every name,
   aloud and run together, in English and with the Nordic and German ears kubb's crowd
   has. The first read (2026-11-21) is why the table below is long.

The runs work. Drafting these lists, they caught names no word list would: Bamboo with
B- nouns (b**oob**atons), Rowan with K- nouns (ro**wank**ings), Sturdy with A- woods
(s**turd**yalder). The full read caught worse that the drafting missed: "Inkasters" after
any word ending in -ch, -d or -k hides two ethnic slurs once the spaces go, and "Yew" said aloud, as many Nordic speakers say an English "j",
is "Jew", which beside Wandering, Sly or Crafty is an antisemitic trope.

When a review finds a near miss: remove the word if it is the problem with every
partner, or add the pair to `never` if it is one partner; then put the near miss in the
blocklist so it cannot come back.

Others learned this the slow way. Terraform's pet names (adjective and nature noun, our
shape) made "massive-woodcock" and "throbbing-tulip" before it checked every word at
build time and dropped woodcock, peacock and cockatoo. Docker's container names lost
"kickass" and "cocky" over the years, then froze. The UK's plate office reads every
combination, sound-alikes included, before each release. Our space is small enough to
read in full, so we do.

### Words taken out

| Word    | List       | Why                                                  |
| ------- | ---------- | ---------------------------------------------------- |
| Bamboo  | woods      | "bamboo" + B- nouns runs into "boob"                 |
| Rowan   | woods      | "rowan" + K- nouns runs into "wank"                  |
| Sturdy  | adjectives | "sturdy" + A- woods runs into "turd"                 |
| Cherry  | woods      | slang                                                |
| Ebony   | woods      | slang, and a word used about people                  |
| Prickly | adjectives | "prick"                                              |
| Pecan   | woods      | said aloud                                           |
| Drillas | teams      | not the game's word: real players say drilling, drillers |
| Inkasters | teams    | run together after -ch, -d, -k: two ethnic slurs, "kink", "stink" |
| Yew     | woods      | said aloud, "Jew": "Wandering Yew", "Sly Yew"; "grandyew" |
| Knotholes | teams    | an insult, and innuendo with most adjectives        |
| Sassy   | adjectives | "Sassy Ash", "Sassy Birch" said aloud; the only "ass" run |
| Tiny    | adjectives | "Tiny Willow" said aloud; a size word a child is teased with |
| Palm    | woods      | a body part, and "Handy Palm"                        |
| Banyan  | woods      | "Banyan Kings" runs into "yanking"                   |
| Lanterns | teams     | run together: "klan", and an anti-Asian slur         |
| Apple   | woods      | a brand, and "-l Apple" runs into a slur for the Sami |
| Super   | adjectives | "Super Kings", a cricket team                        |
| Bouncy  | adjectives | "Bouncy Pear" said aloud                             |
| Hemlock | woods      | the poison                                           |
| Tumblers | teams     | drinking: "Fizzy Tumblers", "Wobbly Tumblers"        |
| Woodpiles | teams    | a racist idiom                                       |
| Picnickers | teams   | a racist false etymology, and "pick knickers" aloud  |
| Farfars | teams      | Swedish for "grandpa's", not "grandpas"              |

None of these was ever released: the first ones went while the lists were drafted, the
rest after the first full read.

## 6. The check at every boundary

A client offers only generated names, but a client is not proof: anyone can send a pitch
any text (the web repo's docs/ROOMS.md, "What is not protected", written for the rooms
server the pitch server replaced). So each place that shows a
name to someone else checks it, and shows a default when it fails:

| Boundary                        | Who runs the check                    | When it fails                        |
| ------------------------------- | ------------------------------------- | ------------------------------------ |
| A member's name in a pitch      | the pitch server, on join and `me`    | the name is dropped: "Player n"      |
| A pitch match's START           | the pitch server, from the header's players and the setup | refused with `bad-name`: the server cannot put a name right inside the start, because the snapshot is hashed and opaque to it |
| A match's snapshot a client is handed (entering a pitch match, a resync, joining part way) | the client: `restore` with `{ snap, names: "check" }`, or `names.check({ snap })` first | not shown: "This match has a name the game did not make" |
| A replay or kept match          | the client: `names.check({ replay })`, and `replayLoad` with `names: "check"` | not played, with the same sentence |
| A lobby (team names, the match's players, members) | the client: `names.check({ document, members })` | the default is shown ("Team A", "Player n") |
| A reel or a share               | the share check (it runs the engine)  | refused: "Type a name" becomes "Pick a name" |
| The pitch card image            | the card renderer                     | the team names are left off          |

**A snapshot is checked whole, by the engine** (since 0.13.4, docs/SESSION.md "Names"). A
snapshot carries each name twice (`opts.teams`, from which a match is made again, and
`save.game.teams`, from which `restore` builds it), makes the players' ids from them and
writes them into the ruling line and the score sheet. A forged start can keep generated
names in `opts` and typed ones in `save`; the pitch server treats the snapshot as opaque,
so its header and meta checks never see them, and a client that read `opts` alone (the
web's first `badNames`) passed it. `names.check` walks every string of the snapshot,
holds each to what the engine writes in that place, checks both copies of each name and
says where they disagree, so a client never has to know which fields reach the screen.
The strict `restore` and `replayLoad` refuse such a match before anything changes; the
plain ones still resume a person's own kept match with the typed names it was saved with.

The pitch server is JavaScript and knows no Kubb, so it needs the words in its own
language. `parse` is short; the web ports it beside a JSON copy of the lists that the
engine writes (`names.words`, docs/SESSION.md "Names"), checked against `tests/names/` so
the two can never disagree. `tests/node/names.test.mjs` holds such a port, written from
`names.words` alone, and proves it gives `names.valid`'s answer on every name and on
thousands of near misses; `names.words`' `hash` tells the server and a client whether they
hold the same words.

Two kinds of text pass a boundary besides generated names:

- **The engine's own defaults.** "Computer" (a computer side and its player), "Team A"
  and "Team B" (a side of several), "Player 1" to "Player 6" (a member with no name, or
  one the check dropped). The engine writes them, nobody types them, and a reel of any
  match against the computer carries "Computer". `names.valid` marks them `default`, and
  `names.words` lists them. "Player n" stops at 6, a side's most (`lobby.TEAM_MAX`):
  "Player 7" is not a default, and a check that took any number would take typed text
  such as "Player 69".
- **A bot's name** (3.0.3, section 15). "Club Bot", "Club Bot 2" and the rest, only where
  the name belongs to a computer: a pitch's computer seat, a match's computer player, a
  side the computer plays whole. A person's name never passes as one.
- **A player's name as a team's.** A side of one player is named after that player (the
  pitch's `matchOptions`, `renameStart`), so a team name on such a side is checked as a
  player name.

**Clients on different patches.** Adding words is a patch (section 7), and an App Store
build cannot take a patch quickly. Left alone, an older client refuses a match whose names
use a word added after it shipped ("This match has a name the game did not make"), though
the words are ours. So a host can give the engine the newest release's words as data
(below, "Words from the host"), and every check takes them.

### Words from the host

Since 1.13.11. The web serves the `names.words` of the release it runs, as JSON; an app
fetches it and gives it to its engine with `kubbCall("names.extend", { words })` (docs/SESSION.md
"Names"), or a Lua host calls `namegen.extend` itself. From then on `names.valid`,
`names.make`, `names.check`, and the strict `restore` and `replayLoad` take a name made from
the added words, as a client with those words bundled would.

- **Checks take bundled and served words; generation uses the bundled words alone.**
  `names.roll`, `names.step`, `names.choices` and `names.all` (and `namegen`'s) never draw
  a served word, and a locked word that is only served is drawn again. So the same seed
  rolls the same name on every client on one release, served words or not, and a client
  offers only words it was reviewed and released with. The new words reach a player on
  the release that bundles them.
- **Only ever more.** The served words must hold every bundled word in its own list and
  every bundled `never` name; they can add words and `never` names, never take one away
  or move a word between lists. A served `never` name is kept only when it holds an added
  word, so served data can never take away a name the bundled lists make. Taking a word
  out stays a release (section 7).
- **The bundled words are the fallback.** Served words that fail any check are ignored and
  change nothing: the words taken before stay (the bundled words when there were none).
  `{ words: null }` goes back to the bundled words.
- **Checked strictly.** The served object has exactly `names.words`' fields; its `rules`,
  `max`, `shapes` and `defaults` are this engine's (a newer rule cannot be sent as data);
  its `version` is a whole number no lower than this engine's; each list is a list of
  strings, each once, an added word one capitalised word of ASCII letters
  (`^%u%l+$`, the lists' own rule) no longer than the longest name, in one list only; each
  `never` name capitalised letters and single spaces, no longer than the longest name; at
  most 1,000 added words and 1,000 added `never` names (`namegen.EXTEND_MAX`), and at most
  256 KB of text (`names.EXTEND_TEXT_MAX`); and its `hash` is the FNV-1a of the rest, made
  as `names.words` makes it.
- **What the hash is for.** It proves the file is whole and was made by the engine's rule,
  not who made it. FNV is not a signature. The served words are trusted as the app's
  own server is: fetch them from the web over HTTPS, never from a pitch, a peer or a
  match. Served words widen what a check accepts and never what is offered, and every
  added word was read in the release that bundled it (section 5).
- **`names.words` stays the bundled words.** It is what this engine was released with; a
  client asking which words it offers or a server copying them reads it. `names.extend`'s
  result names the words the checks use (`version`, `hash`, `served`).

The served words live in the Lua state, for as long as it runs: a client that carries
several engines gives each its words, and a client gives them again after it makes a new
state. Feature `"servedNames"` in `engineVersion().features` says an engine takes them.

**What the check cannot tell.** `names.valid` answers from the words as they are now.
A name made from a word later taken out for safety (section 7) no longer parses, and the
check cannot tell it from typed text: both fail, and both are shown as the default. That
is the intent for a word taken out for safety, and why removing a word is for safety
only.

**Display never checks; boundaries do.** A client shows a member's name the pitch server has checked as it comes. A match's snapshot is the one thing the server cannot check, so there the client is the boundary (the table above). Then
clients on two patches of the engine can sit in one lobby even if one has more words.

What this buys outside the game:

- **Apple.** Guideline 1.2's duties (a filter, reports, blocking) are for apps where
  users "create, generate, upload, share, or otherwise contribute content". The age
  questionnaire defines user-generated content as broad distribution of content users
  created. A name built only from our words is our text. Apple has ruled on nothing
  like it that we found, so the change is defensible, not certain, and the app keeps
  its report path either way.
- **Children's privacy.** COPPA counts a first and last name as personal information,
  and letting a child make personal information public is collecting it. A typed name
  on a public reel can be exactly that. A generated name holds none by construction.
  Epic gives under-13 accounts generated display names for the same reason.
- **Google Play** has the same duties as Apple and no stated exception for preset
  content. The same answer applies when there is an Android app.

## 7. Changing the words

- **Add a word to a theme** (`namewords.themes`, section 12), never to a classic list, run
  `make names`, and read the new names in the diff. If one is a near miss, take the word
  out and put the near miss in the blocklist. The classic lists are what `roll` draws, and
  `roll` names the computer players of a seeded match and the Tournament's neighbours: a
  word added there changes what a seeded match makes, its golden hash, and so needs a
  minor release (found in 2.1: one added adjective moved the corpus's starting hashes).
- A word is one capitalised word of letters (`test_namegen`), in one list only, so a name
  parses one way.
- **Adding a themed word is a patch.** No name changes and no throw changes. The pitch server
  takes a release's words before or with the clients that offer them, and the web serves
  them to older clients (section 6, "Words from the host").
- **Removing a word is for safety only**, and the pull request says so and adds a row
  to "Words taken out". Names holding it
  stop being valid: the pitch shows "Player n", and a client re-rolls that slot the next
  time it opens.
- `namewords.version` goes up with any change to a list or a theme (2 since 2.1.0).

## 8. What comes next

In order, each its own pull request:

1. **The session door.** Done (0.13.3): `kubbCall("names.roll" | "names.step" |
   "names.choices" | "names.make" | "names.valid" | "names.words" | "names.all")`
   (docs/SESSION.md "Names"). The client passes a seed, the session draws from it with
   `plan.rng`. Hash neutral: a patch release. What a client does next is in
   docs/SESSION.md "Names" (first run, the name row, layout, boundaries) and
   docs/CLIENTS.md.
2. **The pitch's check.** The web ports `parse`, takes the words from `names.words`, and
   checks names on join, `me` and START (section 6). The web's part is done: the pitch
   server checks with `backend/pitch-server/names.mjs` (its PROTOCOL.md section 6a), and
   the reels with `names.check`. The reel's and the share's checks
   call the engine they already run. In the engine's pitch reducers (not changed by
   step 1, so a pitch still takes typed names until this is staged):
   - `lineup` is the one reducer where a member's `me.name` becomes a match name. It
     would keep `cleanName`, then put `Player n` in place of a name that is neither
     generated (player kind) nor a default. A typed-name player then plays, and is
     shown to everyone, themselves included, as `Player n`; the match still starts.
   - `matchOptions` names a side of one after its player and a side of several
     `Team A`/`Team B`, so it needs no check of its own once `lineup` has one.
   - `startCheck` could report the players whose `me.name` is not generated (a list
     beside `unknown`) without refusing, so a host can say why a name became
     `Player n`. Refusing START for them would lock older clients out of every pitch.
   - `startMatch` copies names from the players the host passes into `match.players`;
     the snapshot already holds them, so it must not rewrite them (the header and the
     snapshot would disagree).
   - `cleanName`, `joinTeam`, `lobbyOf` and `replayOf` stay as they are: `joinTeam`
     moves ids, not names; `cleanName` is the frozen vectors' and the web's display
     tidy; and nothing rewrites a name already in a kept document or replay (display
     never checks).
   - Any of these is a numbered difference in docs/PITCH.md: nearly every lineup and
     START vector uses typed names ("Ann", "Hanna", emoji), so the vector test needs a
     rule that maps a non-generated name to `Player n` on those steps.
   The reducers run on clients, so they keep honest clients consistent; the pitch
   server's own check (JavaScript, from `names.words`) and the reel's are what hold.
3. **The clients.** Typed names go on the web and the iPhone; the Playdate offers both
   (section 10, decided). The three clients have the name row (the web's
   `src/ui/name-row.js`, the iPhone's `KubbRenderer/NameRow.swift`, the Playdate's Names
   screen).
   First run rolls a name, kept on the device. A name row with Shuffle,
   each word a picker (the crank on the Playdate), a lock per word: Toontown's name shop
   was scroll lists and Shuffle, and players who wanted "their" word in a pure-random
   picker asked for a way to find it. Online, the host rolls the team's name; today a team
   of several is "Team A". Two members with one name in a lobby are told apart there
   (the second shows "II"), never by changing the name. Each client measures its widest
   name in its own font (`names.all`; the Playdate `namegen.all`), as Toontown measured
   its widest name, before it ships.
4. **The App Store answers.** When no typed name is left anywhere a name can be seen,
   "User-generated content" can change on the iPhone's next submission.

## 9. Ideas for later

None of these blocks the first release.

- **Words earned by playing.** Splatoon's titles are an adjective and a subject, each
  half unlocked on its own; Fall Guys' preset nicknames come with levels and rarity. A
  name becomes a record of play: a word for a first king shot, a clean sweep, a season.
  The check stays list membership, so an unearned word sent by a hacked client is still
  a clean word; earning is the client's gate, not the server's.
- **Seasonal and event words**, as Splatoon's festival titles: Midsummer in June, frost
  words in winter, a tournament's word for its weekend.
- **Words that say something**: a level, an inkast habit, the side of the pitch.
- **Other languages.** Each list needs a native speaker's review and its own run checks
  (what3words reviews every language's words, and still tells people to move a square
  when a combination is bad). The English words need a Swedish and a German read too:
  kubb's crowd is Nordic, and German "Mist" is dung. The 2012 generator wanted eight
  languages and never got one.
- **A public team-name page** on throwingwood.com, the 2012 site's job, for real teams.

## 10. Questions for Jamie

The engine decides how names are made. What the game asks of players is Jamie's:

1. **Do typed names go on the web and the iPhone?** Decided by Jamie, 2026-11-21: yes,
   everywhere. Any solo match can be shared to a public reel, so every name on those
   clients can end up public. No typed name is left on either client: the lobby, the
   solo set-up, Settings' "Your name" and the reel's share card all take a generated
   name.
2. **The Playdate.** Decided by Jamie, 2026-11-21: it switches too, for one game
   everywhere, though its names never leave the device. The Names board rolls a name
   and the crank steps a word (`namegen.step`). Saved players keep their typed names
   until someone renames them. **Changed by Jamie, 2026-11-22:** "On the Playdate we
   should allow players to both use the generated names as well as enter their own. On
   the web we have to worry about people putting profanity in that others see. In the
   playdate nobody else can see it so we can allow profiles to have user entered names."
   So the Playdate offers both, a generated name or a typed one, wherever a name is
   made or changed; the web and the iPhone stay generated only. The rule behind it: a
   typed name is allowed where nobody else can see it. Its 10-letter limit (`core/names`) has to reach 16, so
   the Playdate client measures the widest name in its own font first; if the HUD
   cannot fit 16, the engine gets a shorter `namegen.max` for it rather than a second
   word list.
3. **The old generator.** Decided by Jamie, 2026-11-21: `Planet-Kubb/pk-name-generator`
   is archived, with a README note pointing here and a warning against reusing its
   English noun list.
4. **A public name page** on throwingwood.com for real teams (section 9). Recommended:
   later, after the game uses the names.
5. **A Swedish read of the English words.** Recommended before the first client ships:
   someone from the kubb community who speaks Swedish reads the word lists, an hour's
   work. Who reads it is Jamie's call.

## 11. Sources

- Real kubb team names: 228 from the scored games and a decade of the kubb press, read for
  their patterns. None is copied here: generated names should not take a real team's.
- The 2012 generator's lists, `Planet-Kubb/pk-name-generator`.
- Toontown's name shop and generator (open source as open-toontown):
  `toontown/makeatoon/NameGenerator.py` and `NameShop.py`.
- Terraform's pet names: github.com/dustinkirkland/golang-petname issues 14 and 19.
- Docker's names: github.com/moby/moby issue 30374 and the commits that removed
  "kickass" (2017), "cocky" (2019) and froze the list (2022).
- what3words on offensive combinations: support.what3words.com, article 1520642.
- Apple: App Store Review Guidelines 1.2 and 5.1.4; App Store Connect, "Age ratings
  values and definitions".
- COPPA: 16 CFR 312.2 (personal information, collection); the amended rule, Federal
  Register 2025-05904.
- Repeated sounds in names: Journal of Marketing (2010), reported by ScienceDaily,
  2010-10-18.
- Epic's cabined accounts; Splatoon 3's Splashtag titles; Fall Guys' nicknames.

## 12. Themes, reels, bots and pitch names (2.1)

The plan for 2.1, "A more fun name builder", "Pitch names" and "House pitches" (Jamie,
2026-12-08). Hash neutral: no seeded match draws any of it.

### Themes

`namewords.themes` groups words of the three lists under one idea: Wood, Weather, Animals,
The pitch and Old kings. A theme may hold classic words; a word in no classic list is new,
joins its list after the classic words (`namegen.words(list)`), and is checked by every
check like any word. The 2.1 words, 45, each read with every partner (`make names`):

| Theme     | adjectives                                             | woods                                                                    | teams                                                                     |
| --------- | ------------------------------------------------------ | ------------------------------------------------------------------------ | ------------------------------------------------------------------------- |
| Wood      | Seasoned, Whittled                                     | Catalpa, Dogwood, Ironwood, Locust, Magnolia, Mulberry, Rosewood, Tupelo |                                                                           |
| Weather   | Cloudy, Dewy, Foggy, Gusty, Hazy, Rainy, Snowy         |                                                                          | Icicles, Puddles, Raindrops, Snowdrifts, Sunbeams, Whirlwinds             |
| Animals   | Fluffy, Feathery                                       |                                                                          | Hedgehogs, Herons, Magpies, Puffins, Reindeer, Squirrels                  |
| The pitch | Leafy                                                  |                                                                          | Divots, Sidelines, Spinners, Throwers                                     |
| Old kings | Crowned, Regal, Stately                                |                                                                          | Banners, Castles, Crowns, Jesters, Knights, Squires                       |

Left out while drafting, by the rules of section 5: Beech (said aloud), Basswood and
Grassy (the "ass" run), Acacia ("caca"), Hawthorn and Hornbeam ("horn"), Misty (German
"Mist"), Balmy (British "barmy"), Polished ("Polish"), Thrones (slang), Thunderclaps
("clap"), Snowflakes (a political jibe), Loons ("crazy"), Lynxes (a brand), Inkasts (the
"Inkasters" runs), Furry and Bushy.

`names.words` serves each list whole, classic and themed words together, and has no new
field: the served format is 1.13.11's, so a 1.13.11 or later engine takes 2.1's words with
`names.extend` (`tests/lua/session/test_names_compat.lua` runs 1.13.13's own files against
them). The themes themselves are `names.themes`, which no check reads.

### Reels

The builder shows a name as reels: the shape's literal ("The") and a reel per slot
(`names.parts`). `names.spin` turns them with the client's seed: every slot not held gets
another word, from the whole lists or from one theme's words, and `surprise` makes a
whole new name of any shape. Spinning one reel is holding the others. Every result is a
name `valid` takes, within `max`. The shapes are unchanged: a new shape (a player's "of"
part) would be a name no 1.13 engine can parse, so the "the" part stays the team's "The".

### Older clients

The App Store's 2.0 runs engine 1.13.10, which has the classic words alone and no
`names.extend`. It refuses a match whose snapshot holds a themed word ("This match has a
name the game did not make"). A 2.1 client on a pitch that plays on 1.13 sends
`names.fallback`'s name, the same name in classic words (each themed word put in place by
one classic word, the same on every client), until no 2.0 app is left; the test above
checks every themed name's fallback against 1.13.10's own `namegen`. Which name a client
sends where is the client's and the web's call (docs/CLIENTS.md).

### Bots

A house pitch's bots (the plan, "Rotating bots") are named by `names.bot`: a player name
from the whole lists and one of the nine kings (a scene's id), from the pitch's code, the
match's number and the seat, with no draw, so every client and the replay agree. The names
are walked with a step that shares no factor with their count: no two seats of a match
share a name, no bot shares a name with a bot of the match before or after, and a seat's
king moves on four scenes a match.

### Pitch names

`core/pitchnames` (`pitch.name`, `pitch.checkName`, `pitch.houseNames`; docs/PITCH.md
"Pitch names"): a first and a second word from one scene's lists, at most 18 characters,
neither word beginning with the other, not in `pitchnames.never`. A pitch keeps its name
when its scene changes, so the check takes any one scene's words. `make names` writes every
pitch name to `tests/names/pitch.txt`, and `test_namegen` holds each to the blocklist (it
caught "Chalk Lane", "klan", now a never pair). The lists, for Jamie's read:

| Scene         | first                                                                    | second                                                          |
| ------------- | ------------------------------------------------------------------------ | --------------------------------------------------------------- |
| Park          | Acorn, Bluebird, Clover, Daisy, Elmwood, Meadow, Robin, Sunny            | Commons, Field, Green, Grove, Hollow, Lawn, Park, Square        |
| Beach         | Driftwood, Kelp, Pelican, Sandpiper, Seashell, Starfish, Sunset, Tidepool | Bay, Cove, Dunes, Landing, Point, Sands, Shore, Strand          |
| Camping       | Campfire, Cricket, Ember, Firefly, Moonlit, Owl, Pinecone, Starry        | Camp, Clearing, Glade, Hollow, Lodge, Ridge, Trail, Woods       |
| Tournament    | Banner, Bracket, Champion, Golden, Medal, Pennant, Trophy, Victory       | Acres, Commons, Fields, Grounds, Green, Heath, Lawns, Park      |
| Court         | Baseline, Corner, Echo, Rafter, Rally, Rebound, Skylight, Timber         | Arena, Barn, Court, Dome, Gym, Hall, Hangar, House              |
| Snow          | Blizzard, Frostbite, Glacier, Icicle, Northwind, Polar, Sleigh, Snowdrift | Basin, Fjord, Flats, Hollow, Peak, Ridge, Summit, Tundra        |
| Black & White | Chalk, Charcoal, Checker, Domino, Inkwell, Pencil, Silver, Zebra         | Alley, Corner, Crossing, Lane, Row, Square, Street, Studio      |
| Techno        | Circuit, Disco, Laser, Neon, Pixel, Strobe, Synth, Volt                  | Arcade, Deck, Grid, Hub, Loop, Plaza, Tower, Zone               |
| Mars          | Comet, Crater, Dusty, Orbit, Phobos, Rocket, Rover, Rusty                | Base, Canyon, Mesa, Nine, Outpost, Plateau, Ridge, Station      |

The three house pitches' names are proposed, for Jamie's word: Beginner "Sapling Meadow",
Club "Clubhouse Green", Pro "Baseline Grounds". None is a name the generator makes.

## 13. Typed names (3.0.1)

In 3.0 a signed-in player types their own name and the name of each pitch they make
(Jamie, 2026-12-10: the picker "removes a really important thing from players' control").
Guests, Quick Pitches and team names keep generated names, and SHUFFLE stays the easy
way. Bots are named by their level since 3.0.3 (section 15). The plan is the Claude Doc "Throwing Wood 3.0: Players, Pitches, Games", "Typed names".

### Who checks what

Only the api judges a typed name's words: fixed rules, a word list that catches look-alike
spellings, then Claude Haiku, which answers OK or not and offers three names close to what
was typed (each checked again). It vouches for a player's name in their signed card and for
a pitch's name in its record, and the pitch server writes only those into a document. The
engine cannot ask the api, so its check is the shape, the same everywhere: `core/typednames`,
behind `names.typed` and `names.typedRules` (docs/SESSION.md "Names"). Every boundary of
section 6 that takes a player's name now takes one in this shape too (`names.check` marks
it `typed`), and `pitch.checkName`, `setPitch` and `pitchOf` take a pitch's.

### The shape

A name is checked in its clean form: white space made one space and trimmed, and the curly
apostrophes and dashes a phone types made plain (`'` and `-`). `names.typed` returns that
form, and it is what the api keeps. Then, in this order, each refusal a code (`why`):

| Rule                                                                                       | Code          |
| ------------------------------------------------------------------------------------------ | ------------- |
| UTF-8 text                                                                                 | `text`        |
| already in its clean form                                                                  | `clean`       |
| 3 to 24 characters                                                                         | `short`, `long` |
| no `@` (an email or a handle)                                                              | `handle`      |
| no link: `http` or `www` in its letters, or a full stop between a letter or digit and two letters, accented ones too (`x.co`, `café.fr`) | `link`   |
| only Latin letters (accents included: U+00C0 to U+024F, U+1E00 to U+1EFF, less × ÷ and the click letters), digits, space and `' - . &` | `character` |
| at least one letter                                                                        | `letter`      |
| at most 4 digits                                                                           | `digits`      |
| punctuation only after a letter, digit or space, never two together, never last but a full stop | `punctuation` |
| not one of the engine's own names: Computer, Team A, Team B, Player and a number           | `default`     |
| no word that poses as a bot: bot, bots, robot, robots, computer, computers, cpu           | `bot`         |
| no word that poses as the game's people: admin, administrator, moderator, official, staff  | `staff`       |
| not the game: throwingwood, pitchside, planetkubb, kubbengine in its letters               | `game`        |
| a pitch: not a house pitch's name                                                          | `house`       |
| not a name the generators never make (section 5, `never`), in any case                    | `never`       |

Only Latin letters: a look-alike from another alphabet (a Cyrillic А in "Аdmin") cannot get
in, and the api's word list and Haiku read the rest. A decomposed accent (a letter and a
combining mark) is a character the rules refuse: clients normalise to NFC first. A typed
name may be a generated one (a player keeping the name they had): `names.typed` says
`generated`, and every check took it already.

`NAME_MAX`, a member's longest name, is 24 since 3.0.1 (16 before), so the pitch never cuts a
typed name (docs/PITCH.md, difference 15). The notation's header keeps every allowed
character; a player's id is made from the ASCII letters as before ("Zoë" is `zo`, a name
with none `p`).

### Older engines

Engines 1.13 (the App Store's 2.0) and 2.1 take generated names alone. A pitch that plays
either keeps generated names: a 3.0 client sends `names.fallback { kind: "player", text }`
for a typed player's name (a classic player name, from the text's FNV-1a, which 1.13.10's
own `namegen` takes; `test_names_compat`) and `names.fallback { kind: "pitch", text, scene }`
for a typed pitch's (a made name of that scene, from 2.1's lists). Both are the same on
every client, so a 2.0 or 2.1 app never receives a typed name.

## 14. Tags (3.0.2)

Names can be changed and are not unique, so players and pitches each carry a tag that is
both (Jamie, 2026-12-10: "those tags are immutable and guaranteed unique"). Since then games
have tags too: one pool serves players, pitches and games, and a tag is their public id.

- **The form.** "#" and 8 characters of `23456789ABCDEFGHJKMNPQRSTVWXYZ` (no 0, 1, I, L, O
  or U), for example #K7QM3RXT. `core/tags` checks it, behind `names.tag { text }` ->
  `{ ok, tag }` (with or without the "#", any case; `tag` is the one form, "#" and
  capitals) and `names.tagRules {}` -> `{ prefix, alphabet, length }` for the JavaScript
  and Swift ports (docs/SESSION.md "Names"). Shown and stored in the one form.
- **Who makes it.** The api, which keeps every tag unique across the pool. The engine
  never makes one: it checks the form and carries a pitch's tag.
- **Who has none.** Guests, bots and Quick Pitches.
- **Not the code.** A pitch's tag is not its code (the link a player joins by).
- **A pitch's** is in its document's `pitchTag`, written once by `pitch.setPitch` and read
  by `pitch.pitchOf` (docs/PITCH.md "The pitch and the game").
- **A player's** rides in their signed card, which the pitch server relays with the member.
  The engine needs nothing for it beyond the check: `lineup` takes a member's name, level
  and throw alone, so a tag in `me` never reaches the document, a match, a replay or a
  hash.
- **A game's** is the api's, given when the game is kept; the engine carries nothing for it.

## 15. Bot names (3.0.3)

Jamie, 2026-12-10: bots are named "<Level> Bot", "Beginner Bot", "Club Bot", "Pro Bot", and
numbered when a side has several ("Club Bot 2"), with no more rolled player names for a
computer seat ("Plucky Poplar · bot · Pro"). Generated names are for anonymous players;
account holders use their own (section 13).

- **The names.** `core/botnames`: a level's word and "Bot"; the first of a level on a side
  has no number, the next are 2 to 6 (a side's most). 18 names in all, behind
  `names.botName { level, n? }` and `names.botRules {}` (docs/SESSION.md "Names"). There is
  no "Club Bot 1".
- **Who names a seat.** The pitch's `lineup`, from the seat's level and its place on its
  side in throwing order, when every member on the pitch (watchers too) announces
  `"botNames"` in `me.features` (believed only while its `engine` names 3.0.3 or later);
  with any member that does not (3.0.0 to 3.0.2, which
  refuse a bot name), a generated player name rolled from the seat's number instead, so re-levelling, moving or removing a seat renames the seats by
  the same rule and every client shows the same. `addComputer` keeps no name (its `seed` is
  no longer needed), unless it is given a generated name; a seat from before 3.0.3 keeps
  the generated name it was rolled. The document never stores a bot name: `lobbyOf` drops
  one, as it drops any name that is not generated, and the lineup gives it again.
- **Where a bot name passes.** Only where the name belongs to a computer, wherever the
  engine can tell: a pitch document's `computers.<id>.name`; a match header's `players`
  entry with `cpu: true` or a seat id; in a snapshot (and a replay's setup or start), a
  player whose options entry has `cpu: true` or a seat id as its key, every player and the
  team of a side the computer plays whole (`cpu`), and the team of a side of one computer
  player. `names.check` marks it `bot`. A member's `me.name`, the host's team names and a
  person's place in a match refuse it ("not a generated name"), and a typed name with
  "bot" in it is refused already (section 13, `bot`): nobody poses as a bot. The level word
  is not held to the seat's level.
- **What stays.** A side the computer plays whole is still "Computer" by default, in the
  pitch (`matchOptions`, whose frozen vectors say so) and in `newMatch` (a computer player
  with no name is still rolled from the match's seed there): those defaults are in the
  golden matches' hashes. A client names its solo card's computer side itself
  (`names.botName`, as `teams.<side>.name`); the check takes it there. A house pitch's
  bots (`names.bot`, section 12) are unchanged while house pitches wait.
- **Older engines.** An engine before 3.0.3 refuses a bot name in a match ("This match has
  a name the game did not make"). A pitch that plays 1.13 or 2.1 keeps the old names:
  the host passes the pitch's engine to `lineup`, which then names a seat with none
  "Computer", a default every engine takes; and on such a pitch the host still passes a
  generated `name` to `addComputer` if it wants a seat named as before. 3.0.0 to 3.0.2 share
  3.0's matches but refuse a bot name, and share 3.0's engine string: a 3.0.3 member
  announces `"botNames"` in `me.features` (`pitch.announce` adds it), and the lineup gives
  bot names only when every member does; else generated seat names, which every engine
  takes (docs/CLIENTS.md "3.0.3").
