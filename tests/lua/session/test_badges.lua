-- Badges (session/badges.lua, session/badgefacts.lua; docs/BADGES.md; since 2.1.0): the
-- first-Monday season rule, the king's adornment, counting and what is new, and a finished
-- match's facts from its log as a replay rebuilds it, through kubbCall("badges.<name>").
import "tests/lua/session/helpers" -- scriptedAction
import "session/session"
import "session/json"
import "session/api"
import "core/history"
import "core/autothrow"
tw.web.session.useTune("pointer")
local session, json, badges, autothrow = tw.web.session, tw.web.json, tw.web.badges, tw.autothrow

local function call(name, a)
	local out = json.decode(kubbCall("badges." .. name, json.encode(a or json.object())))
	assert(type(out) == "table" and out.error == nil, "badges." .. name .. ": " .. tostring(out and out.error))
	return out
end

-- ---------- seasons ----------

test("a season starts on the first Monday of its month", function()
	-- December 2026's first Monday is the 7th; January 2027's the 4th; February 2027's the 1st
	expect.eq(badges.season("2026-12-06"), "2026-11")
	expect.eq(badges.season("2026-12-07"), "2026-12")
	expect.eq(badges.season("2026-12-31"), "2026-12")
	expect.eq(badges.season("2027-01-03"), "2026-12", "before January's first Monday: December's")
	expect.eq(badges.season("2027-01-04"), "2027-01")
	expect.eq(badges.season("2027-02-01"), "2027-02", "a month that starts on a Monday")
	expect.eq(badges.season("2028-02-29"), "2028-02", "a leap day")
	expect.eq(badges.season("2027-02-29"), nil, "not a day")
	expect.eq(badges.season("2027-1-4"), nil, "not YYYY-MM-DD")
	expect.eq(badges.season(20270104), nil)
	local d = badges.seasonDays("2026-12")
	expect.eq(d.start, "2026-12-07")
	expect.eq(d.ends, "2027-01-03")
	d = badges.seasonDays("2027-01")
	expect.eq(d.start, "2027-01-04")
	expect.eq(d.ends, "2027-01-31", "February's season starts on the 1st")
	expect.eq(badges.seasonDays("2027-13"), nil)
end)

test("every day of four years is in the season whose days hold it", function()
	local y, m, d = 2026, 1, 1
	local DAYS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
	for _ = 1, 4 * 366 do
		local date = string.format("%04d-%02d-%02d", y, m, d)
		local s = badges.season(date)
		local r = badges.seasonDays(s)
		expect.truthy(r.start <= date and date <= r.ends, date .. " in " .. s)
		expect.eq(badges.days(badges.parseDate(r.start)) % 7, 4, "a season starts on a Monday") -- day 4 was a Monday
		d = d + 1
		local len = DAYS[m] + ((m == 2 and y % 4 == 0) and 1 or 0)
		if d > len then d, m = 1, m + 1 end
		if m > 12 then m, y = 1, y + 1 end
	end
end)

test("the season call", function()
	local r = call("season", { date = "2027-01-03" })
	expect.eq(r.ok, true)
	expect.eq(r.season, "2026-12")
	expect.eq(r.start, "2026-12-07")
	expect.eq(r.ends, "2027-01-03")
	r = call("season", { season = "2027-01" })
	expect.eq(r.start, "2027-01-04")
	expect.eq(call("season", { date = "soon" }).ok, false)
end)

-- ---------- the king's adornment ----------

test("the king's adornment steps at 10, 30 and 60 levels", function()
	local want = { [0] = 0, [9] = 0, [10] = 1, [29] = 1, [30] = 2, [59] = 2, [60] = 3, [100] = 3 }
	for n, step in pairs(want) do
		expect.eq(badges.adornment(n), step, n .. " levels")
		expect.eq(call("adornment", { levels = n }).step, step)
	end
	local most = 0
	for _ = 1, #badges.DEFS do most = most + 3 end
	expect.truthy(most >= 60, "the golden crown can be reached")
end)

-- ---------- counting ----------

local function rec(t)
	local r = { where = "pitch", date = "2027-01-05", season = "2027-01", result = "lost", scene = "day", surface = "grass" }
	for k, v in pairs(t or {}) do r[k] = v end
	return r
end

local function byId(c)
	local out = {}
	for _, b in ipairs(c.badges) do out[b.id] = b end
	return out
end

test("the badges are well formed", function()
	local seen = {}
	for _, d in ipairs(badges.DEFS) do
		expect.truthy(not seen[d.id], "one " .. d.id)
		seen[d.id] = true
		expect.truthy(badges.FAMILY_NAMES[d.family], d.id .. "'s family")
		expect.eq(#d.levels, 3, d.id .. "'s levels")
		expect.truthy(d.levels[1] >= 1 and d.levels[1] < d.levels[2] and d.levels[2] < d.levels[3], d.id .. " levels rise")
		expect.truthy(type(d.words) == "string" and d.words:sub(-1) == ".", d.id .. "'s words")
		expect.eq(d.season, nil, "no 2.1 badge is a season's")
	end
	local l = call("list")
	expect.eq(#l.badges, #badges.DEFS)
	expect.eq(l.badges[2].id, "triple")
	expect.eq(l.badges[2].levels.club, 10)
	expect.eq(l.adornments[3], 60)
end)

test("counts and levels from stored facts", function()
	local list = {}
	for i = 1, 12 do list[i] = rec { result = i <= 10 and "won" or "lost", triples = i == 1 and 3 or 0, doubles = 2 } end
	local c = badges.count(list)
	local b = byId(c)
	expect.eq(b.winner.count, 10)
	expect.eq(b.winner.level, "club")
	expect.eq(b.winner.next, 50)
	expect.eq(b.triple.count, 3)
	expect.eq(b.triple.level, "beginner")
	expect.eq(b.double.count, 24)
	expect.eq(b.double.level, "club")
	expect.eq(b.played.count, 12)
	expect.eq(b.comeback.level, nil)
	expect.eq(b.comeback.next, 1)
	local levels = 0
	for _, x in ipairs(c.badges) do levels = levels + (({ beginner = 1, club = 2, pro = 3 })[x.level] or 0) end
	expect.eq(c.levels, levels)
	expect.eq(c.adornment, badges.adornment(levels))
end)

test("Win streak: the most wins in a row, oldest first; a loss ends it, an unfinished match does not", function()
	local function streak(results)
		local list = {}
		for i, r in ipairs(results) do list[i] = rec { result = r } end
		return byId(badges.count(list)).winStreak
	end
	local w = streak { "won", "won", "lost", "won", "won", "won", "won", "lost", "won" }
	expect.eq(w.count, 4)
	expect.eq(w.level, "beginner")
	expect.eq(w.next, 5)
	expect.eq(streak { "won", "won", "lost", "won" }.level, nil, "two in a row is not yet a streak")
	expect.eq(streak { "won", "won", "unfinished", "won" }.count, 3, "a match with no result neither adds nor breaks")
	local ten = {}
	for i = 1, 10 do ten[i] = "won" end
	expect.eq(streak(ten).level, "pro")
	-- a bot's seat is skipped, so it neither adds nor breaks
	local list = { rec { result = "won" }, rec { result = "lost", bot = true }, rec { result = "won" }, rec { result = "won" } }
	expect.eq(byId(badges.count(list)).winStreak.count, 3)
	-- a device match counts toward Matches, so toward the streak
	list = { rec { result = "won", where = "device" }, rec { result = "won" }, rec { result = "won", where = "device" } }
	expect.eq(byId(badges.count(list)).winStreak.level, "beginner")
	expect.eq(badges.byId.bestOfFive, nil, "Best of five is retired")  ---@diagnostic disable-line: undefined-field
end)

test("bots earn nothing (nor 2.1.0's Kid facts); a device match only Throws and Matches", function()
	local c = byId(badges.count { rec { result = "won", bot = true, triples = 5 }, rec { result = "won", kid = true, triples = 5 } })
	expect.eq(c.winner.count, 0)
	expect.eq(c.triple.count, 0)
	c = byId(badges.count {
		rec { where = "device", result = "won", triples = 1, host = true, pitch = "ABCD", scene = "mars" },
		rec { where = "elsewhere", result = "won" },
	})
	expect.eq(c.winner.count, 1, "a device match counts toward Matches")
	expect.eq(c.triple.count, 1, "and Throws")
	expect.eq(c.host.count, 0, "not Together")
	expect.eq(c.allScenes.count, 0, "nor Rhythm and range")
end)

test("Together and Rhythm count the api's fields", function()
	local list = {}
	for i = 1, 12 do
		list[i] = rec { pitch = i <= 10 and "WOOD" or "BIRCH", host = i % 2 == 0, opponents = { "acct-a", "acct-a", i <= 3 and "acct-b" or nil },
			countries = i == 1 and { "SE", "US", "DE" } or { "SE", "SE", "US" }, scene = ({ "day", "beach", "mars" })[i % 3 + 1],
			full = i == 2, accounts = i == 2 and 12 or 2, season = i <= 6 and "2027-01" or "2027-02" }
	end
	list[13] = rec { full = true, accounts = 11 }
	local c = byId(badges.count(list))
	expect.eq(c.regular.count, 10)
	expect.eq(c.regular.level, "beginner")
	expect.eq(c.host.count, 6)
	expect.eq(c.rivals.count, 12, "one opponent, once a match")
	expect.eq(c.threeCountries.count, 1)
	expect.eq(c.fullPitch.count, 1, "six on six with twelve accounts")
	expect.eq(c.allScenes.count, 3)
	expect.eq(c.allScenes.level, "beginner")
	expect.eq(c.yearOfKubb.count, 2)
end)

test("kubb night: a game on one pitch in 4 of any 6 weeks", function()
	-- Mondays from 2027-01-04; a week is Monday to Sunday
	local function night(dates, pitch)
		local l = {}
		for i, d in ipairs(dates) do l[i] = rec { date = d, pitch = pitch or "WOOD" } end
		return badges.nights(l)
	end
	expect.eq(night { "2027-01-04", "2027-01-10" }, 0, "two games in one week")
	expect.eq(night { "2027-01-04", "2027-01-11", "2027-01-18" }, 0, "three weeks")
	expect.eq(night { "2027-01-04", "2027-01-11", "2027-01-25", "2027-02-14" }, 1, "the fourth in six weeks")
	expect.eq(night { "2027-01-04", "2027-01-11", "2027-01-25", "2027-02-15" }, 0, "the fourth in the seventh week")
	expect.eq(night { "2027-01-04", "2027-01-11", "2027-01-18", "2027-01-25", "2027-02-01" }, 2)
	-- the same weeks on two pitches are not one pitch's
	local l = {}
	for i, d in ipairs { "2027-01-04", "2027-01-11", "2027-01-18", "2027-01-25" } do
		l[i] = rec { date = d, pitch = i % 2 == 0 and "WOOD" or "BIRCH" }
	end
	expect.eq(badges.nights(l), 0)
	-- a missed week takes nothing away
	expect.eq(night { "2027-01-04", "2027-01-11", "2027-01-18", "2027-01-25", "2027-06-07" }, 1)
end)

test("a badge with a season counts only that season's matches", function()
	local def = { id = "december10", family = "matches", name = "December", words = "Ten matches in December.",
		levels = { 10, 20, 30 }, measure = "matches", test = "played", season = "current" }
	table.insert(badges.DEFS, def)
	badges.byId[def.id] = def
	local ok, err = pcall(function()
		local list = {}
		for i = 1, 14 do list[i] = rec { season = i <= 10 and "2026-12" or "2027-01" } end
		expect.eq(byId(badges.count(list, { season = "2026-12" })).december10.level, "beginner")
		expect.eq(byId(badges.count(list, { season = "2027-01" })).december10.count, 4)
		expect.eq(byId(badges.count(list)).december10.count, 0, "no season given: nothing")
		def.season = "2026-12"
		expect.eq(byId(badges.count(list)).december10.count, 10, "a fixed season")
		expect.eq(byId(badges.count(list)).played.count, 14, "the others count every match")
	end)
	table.remove(badges.DEFS)
	badges.byId[def.id] = nil
	assert(ok, err)
end)

test("what is new from one count to the next", function()
	local before = badges.count { rec { result = "won" } }
	local list = {}
	for i = 1, 10 do list[i] = rec { result = "won", triples = i == 1 and 1 or 0 } end
	local after = badges.count(list)
	local d = badges.diff(before, after)
	local ch = {}
	for _, c in ipairs(d.changes) do ch[c.id] = c end
	expect.eq(ch.winner.from, "beginner")
	expect.eq(ch.winner.to, "club")
	expect.eq(ch.winner.name, "Winner")
	expect.eq(ch.triple.from, nil)
	expect.eq(ch.triple.to, "beginner")
	expect.eq(ch.played, nil, "played is Beginner before and after")
	expect.eq(#badges.diff(after, before).changes, 0, "a level is never taken away")
	-- maps of levels too, through the door
	local r = call("diff", { before = { winner = "club" }, after = { winner = "pro", comeback = "beginner", nope = "pro" } })
	expect.eq(#r.changes, 2)
	expect.eq(r.changes[1].id, "winner")
	expect.eq(r.changes[2].id, "comeback")
	-- the count's own result, through JSON, as a client keeps it
	r = call("diff", { before = json.decode(json.encode(before)), after = call("count", { matches = list }) })
	expect.eq(#r.changes, #d.changes)
	expect.eq(r.adornment.to, 0)
end)

-- ---------- a match's facts ----------

test("a tight drill: kubbs whose footprints touch", function()
	local touching = tw.web.badgefacts.touching
	local function k(id, x, y, angle, standing)
		return { id = id, pose = { x = x, y = y, angle = angle or 0, standing = standing ~= false } }
	end
	-- standing kubbs are 7 cm square
	local t = touching { k("a", 0, 5), k("b", 0.075, 5), k("c", 1, 5) }
	expect.eq(t.a, true)
	expect.eq(t.b, true)
	expect.eq(t.c, nil)
	t = touching { k("a", 0, 5), k("b", 0.085, 5) }
	expect.eq(next(t), nil, "a gap of 1.5 cm is not touching")
	t = touching { k("a", 0, 5, math.pi / 4), k("b", 0.12, 5, math.pi / 4) }
	expect.eq(next(t), nil, "turned 45 degrees, corner to corner 2 cm apart")
	t = touching { k("a", 0, 5, math.pi / 4), k("b", 0.09, 5) }
	expect.eq(t.a, true, "a corner against a face")
end)

local START = { year = 2027, month = 1, day = 5, hour = 19, min = 0 }

-- Play a match and keep what a pitch keeps: the options, the hash at the start, every
-- action with the hash after it. A person's throws are scripted human throws.
local function record(setup)
	local o = json.decode(json.encode(setup))
	o.mode = "match"
	local s = session.new(o)
	local h0 = s:hash()
	local log = {}
	local r = autothrow.rng(77)
	local guard = 0
	while s:need().kind ~= "over" do
		guard = guard + 1
		assert(guard < 3000, "the match ends")
		local a
		if session.cpuThrow(s, s.setup) then
			a = s:cpuAction()
		else
			a = scriptedAction(s, r, (s.setup.kind == "toss") and 4 / autothrow.tune.drillScale or 1)
		end
		assert(s:apply(a).ok ~= false)
		log[#log + 1] = { a = a, h = s:hash() }
	end
	return { setup = setup, h0 = h0, log = log }, s
end

local PERSON = { seed = 9, cpu = "B", computer = "pro", raising = "auto", start = START,
	teams = { A = { name = "North", players = { { name = "Alex" } } }, B = { name = "South", players = { { name = "Sam" } } } } }

local played, kept = record(PERSON)

test("a match's facts: each seat's, from its log", function()
	local d = json.decode(json.encode(played))
	d.date, d.where = "2027-01-05", "pitch"
	local f = call("facts", d)
	expect.eq(f.ok, true, f.why)
	local g = kept.m.game
	expect.eq(f.match.winner, g.winner)
	expect.eq(f.match.how, g.how)
	expect.eq(f.match.season, "2027-01")
	expect.eq(f.match.scene, "day")
	expect.eq(f.match.surface, "grass")
	expect.eq(f.match.kid, nil, "no kid fact since 2.1.1")
	expect.eq(f.match.people.A, 1)
	expect.eq(f.match.people.B, 0)
	expect.eq(#f.seats, 2)
	local A, B = f.seats[1], f.seats[2]
	expect.eq(A.bot, false)
	expect.eq(A.level, nil, "a person has no bot level")
	expect.eq(B.bot, true)
	expect.eq(B.level, "pro")
	expect.eq(A.vsBot, "pro")
	expect.eq(B.vsBot, nil)
	expect.eq(A.result, g.winner == "A" and "won" or "lost")
	expect.eq(B.result, g.winner == "B" and "won" or "lost")
	-- the throws agree with the sheet's statistics (core/history)
	local stats = tw.history.gameStats(g)
	for _, seat in ipairs(f.seats) do
		local st = stats[g.teams[seat.side].players[seat.seat].id]
		expect.eq(seat.throws, st.batons, seat.side .. " throws")
		expect.eq(seat.field, st.field, seat.side .. " field")
		expect.eq(seat.base, st.base, seat.side .. " base")
		local f2, t3, sum = 0, 0, 0
		for k, n in ipairs(seat.fieldPerThrow) do
			sum = sum + k * n
			if k == 2 then f2 = n elseif k >= 3 then t3 = t3 + n end
		end
		expect.eq(sum, seat.field, "field kubbs per throw add up")
		expect.eq(seat.doubles, f2)
		expect.eq(seat.triples, t3)
		expect.eq(seat.season, "2027-01")
		expect.eq(seat.where, "pitch")
		expect.eq(seat.comeback, seat.result == "won" and seat.behind >= 3)
	end
	expect.eq(f.match.score.A.base, A.base)
	expect.truthy(not (A.firstBase and B.firstBase), "one first baseline kubb")
	expect.truthy((A.base + B.base == 0) or A.firstBase or B.firstBase, "someone took the first")
	expect.eq(A.king or B.king, g.how == "king", "the king's end is the thrower's")
	if g.how == "king" then
		expect.eq((A.king and A or B).result, "won")
		expect.truthy((A.king and A or B).cleanTurns >= 1, "a king shot is a clean turn")
	end
	-- counted: the bot's seat earns nothing, the person's what the facts say
	local cA, cB = byId(badges.count { A }), byId(badges.count { B })
	expect.eq(cA.played.level, "beginner")
	expect.eq(cB.played.count, 0)
end)

test("the same facts from the same inputs, every time", function()
	local d = json.decode(json.encode(played))
	d.date, d.where = "2027-01-05", "device"
	local one = kubbCall("badges.facts", json.encode(d))
	local two = kubbCall("badges.facts", json.encode(d))
	expect.eq(one, two)
	local f = json.decode(one)
	expect.eq(f.seats[1].where, "device")
end)

test("the facts door refuses what it cannot rebuild", function()
	local function facts(change)
		local d = json.decode(json.encode(played))
		d.date, d.where = "2027-01-05", "pitch"
		change(d)
		return call("facts", d)
	end
	local r = facts(function(d) d.date = "2027-01-32" end)
	expect.eq(r.ok, false)
	expect.truthy(r.why:find("date"), r.why)
	r = facts(function(d) d.where = nil end)
	expect.truthy(r.why:find("where"), r.why)
	r = facts(function(d) table.remove(d.log) end)
	expect.eq(r.ok, false)
	expect.truthy(r.why:find("not over"), r.why)
	r = facts(function(d) d.log[3].h = "00000000" end)
	expect.eq(r.ok, false)
	expect.truthy(r.why:find("rebuild"), r.why)
	r = facts(function(d) d.log = nil end)
	expect.eq(r.ok, false)
	r = facts(function(d) d.engine = "0.9" end)
	expect.eq(r.ok, false, "another engine's match")
end)

test("a best of five's deciding game", function()
	local d = json.decode(json.encode(played))
	d.date, d.where = "2027-01-05", "pitch"
	local w = kept.m.game.winner
	local l = w == "A" and "B" or "A"
	d.series = { of = 5, games = { { n = 1, win = w }, { n = 2, win = l }, { n = 3, win = w }, { n = 4, win = w } } }
	local f = call("facts", d)
	expect.eq(f.match.series.winner, w)
	expect.eq(f.match.series.decidedNow, true)
	for _, s in ipairs(f.seats) do
		expect.eq(s.seriesOf, 5)
		expect.eq(s.seriesWon, s.side == w)
	end
	d.series.games[#d.series.games + 1] = { n = 5, win = l }
	f = call("facts", d)
	expect.eq(f.match.series.decidedNow, false, "a game after the series was decided is not its decider")
	for _, s in ipairs(f.seats) do
		expect.eq(s.seriesWon, false, "a game after the series was decided is not its decider")
	end
end)

test("no Kid match since 2.1.1: the Kid computer is a level the engine does not know (club)", function()
	local setup = { seed = 4, cpu = "B", computer = "kid", raising = "auto", start = START, maxTurns = 6,
		teams = { A = { name = "North", players = { { name = "Alex" } } }, B = { name = "South", players = { { name = "Sam" } } } } }
	local d = record(setup)
	d.date, d.where = "2027-01-05", "device"
	local f = call("facts", json.decode(json.encode(d)))
	expect.eq(f.ok, true, f.why)
	expect.eq(f.match.kid, nil)
	expect.eq(f.seats[2].level, "club")
end)
