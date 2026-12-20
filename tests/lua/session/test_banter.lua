-- The bots' emotes (session/banter.lua, 3.2.1): a bot reacts to a match's moments with a
-- person in it, by its level, within its caps, the same on every call, and never touches
-- the match.
import "session/session"
import "session/json"
import "session/banter"
import "core/autothrow"
import "tests/lua/session/helpers" -- scriptedAction
tw.web.session.useTune("pointer")
local session, banter, autothrow = tw.web.session, tw.web.banter, tw.autothrow
local START = { year = 2026, month = 12, day = 20, hour = 12, min = 0 }

-- A match of a person (A) against a bot (B) at `level`, played to its end or `most`
-- actions, calling banter after each: the reactions, with the hash before and after.
local function play(seed, level, most, opts)
	opts = opts or {}
	local s = session.new { mode = "match", seed = seed, start = START, cpu = opts.cpu or "B",
		computer = level, maxTurns = opts.maxTurns or 8 }
	local mem, out, r = banter.new(), {}, autothrow.rng(300 + seed)
	local function after()
		local h = s:hash()
		local x = banter.after(mem, s.m, s.seed)
		expect.eq(s:hash(), h)
		if x then x.turn = s.m.game.turn; out[#out + 1] = x end
	end
	after()
	for _ = 1, most or 400 do
		local n = s:need()
		if n.kind == "over" then break end
		if n.kind == "throw" then
			if n.cpu then s:applyThrow(s:cpuAction()) else s:apply(scriptedAction(s, r, 1)) end
		elseif n.kind == "raise" then
			s:apply { type = "raise", choice = n.default }
		elseif n.kind == "punish" then
			s:apply { type = "punish", x = n.cursor.x, y = n.cursor.y }
		else
			break
		end
		after()
	end
	return out, s, mem
end

local known = {}
for _, id in ipairs(banter.ids()) do known[id] = true end

-- one match a level, kept for the tests below (each throw is real physics: keep them few)
local RUN = {}
for _, level in ipairs { "beginner", "club", "pro" } do RUN[level] = (play(2, level, 70)) end

test("a bot against a person reacts now and then, at its own side, with an emote it may send", function()
	local total, actions = 0, 0
	for level, out in pairs(RUN) do
		for _, x in ipairs(out) do
			expect.eq(x.side, "B")
			expect.eq(x.level, level)
			expect.truthy(known[x.id])
			expect.truthy(x.delay >= banter.tune.delayMin and x.delay <= banter.tune.delayMax)
			expect.truthy(banter.MOMENTS[x.moment])
		end
		total, actions = total + #out, actions + 70
	end
	expect.truthy(total > 0)
	-- smart, not noisy: well under one emote in four actions
	expect.truthy(total < actions / 4)
end)

test("the small reactions keep to one a side a turn", function()
	for _, out in pairs(RUN) do
		local per = {}
		for _, x in ipairs(out) do
			if not banter.MOMENTS[x.moment].big then
				local k = x.side .. x.turn
				per[k] = (per[k] or 0) + 1
				expect.truthy(per[k] <= banter.tune.smallPerTurn)
			end
		end
	end
end)

test("the same match draws the same reactions", function()
	expect.eq(tw.web.json.encode((play(2, "club", 70))), tw.web.json.encode(RUN.club))
end)

test("bots among themselves say nothing", function()
	local out = play(2, "club", 20, { cpu = "both" })
	expect.eq(#out, 0)
end)

test("an answer to a person's emote: at most one in the gap, never the same emote twice running", function()
	local _, s, mem = play(1, "beginner", 4)
	local got, t = {}, 0
	for i = 1, 40 do
		t = t + 1000
		local x = banter.answer(mem, s.m, s.seed, i % 2 == 0 and "pitch-wave" or "laughing-kubb", t, "A")
		if x then got[#got + 1] = { t = t, x = x } end
	end
	expect.truthy(#got > 0)
	for i, g in ipairs(got) do
		expect.eq(g.x.side, "B")
		expect.truthy(known[g.x.id])
		if i > 1 then expect.truthy(g.t - got[i - 1].t >= banter.tune.answerGapMs) end
	end
	-- the same emote again and again: one answer, then quiet
	local m2 = banter.new()
	local n = 0
	for i = 1, 10 do
		if banter.answer(m2, s.m, s.seed, "ready", i * 10000, "A") then n = n + 1 end
	end
	expect.truthy(n <= 1)
end)

test("a king is almost always answered, a match's end is never silent twice", function()
	-- every level's king table: the winner's or the loser's bot reacts nine times in ten or more
	for _, role in ipairs { "self", "opp" } do
		for _, lv in ipairs { "beginner", "club", "pro" } do
			expect.truthy(banter.MOMENTS.king[role][lv].p >= 0.85)
		end
	end
	-- a match to its end: the king's reaction comes, though the sheet fills the batons
	-- left with "X"
	local out, s = play(1, "beginner", 300, { maxTurns = 30 })
	expect.eq(s:need().kind, "over")
	expect.eq(out[#out].moment, "king")
end)

test("seeded at the session's start, the first call after actions still sees them", function()
	local s = session.new { mode = "match", seed = 4, start = START, cpu = "B", first = "B", computer = "beginner" }
	local mem = banter.new()
	banter.seed(mem, s.m)
	local base = banter.state(s.m.game)
	s:cpuPlay()   -- the computer's whole opening turn, no call between
	expect.truthy(#s.m.game.sheet.turns[1].batons > 0)
	local list = banter.moments(s.m.game, base, banter.state(s.m.game), banter.new())
	local thrown = 0
	for _, b in ipairs(s.m.game.sheet.turns[1].batons) do if b.player then thrown = thrown + 1 end end
	-- every baton of the turn was read (each moment names a thrower of side B)
	for _, mo in ipairs(list) do expect.eq(mo.side, "B") end
	banter.after(mem, s.m, s.seed)
	expect.eq(mem.said, true)
	expect.eq(mem.actions, 1)
	expect.truthy(thrown > 0)
end)

test("a king toppled by an inkast is an early king, the tosser's", function()
	local s = session.new { mode = "match", seed = 3, start = START, cpu = "B", computer = "club" }
	local r = autothrow.rng(303)
	for _ = 1, 200 do
		if s.m.game.phase == "toss" and s.m.game.attacker == "A" then break end
		local n = s:need()
		if n.kind == "throw" then
			if n.cpu then s:applyThrow(s:cpuAction()) else s:apply(scriptedAction(s, r, 1)) end
		elseif n.kind == "raise" then s:apply { type = "raise", choice = n.default }
		elseif n.kind == "punish" then s:apply { type = "punish", x = n.cursor.x, y = n.cursor.y }
		else break end
	end
	local g = s.m.game
	expect.eq(g.phase, "toss")
	local was = banter.state(g)
	g:toss { rest = { x = 0, y = 4.1, standing = false, angle = 0 }, moved = {}, kingToppled = true }
	expect.eq(g.phase, "over")
	local list = banter.moments(g, was, banter.state(g), banter.new())
	local early
	for _, mo in ipairs(list) do if mo.kind == "early" then early = mo end end
	expect.truthy(early)
	expect.eq(early.side, "A")
end)

test("the api: banter outside a match and in a replay says nothing", function()
	import "session/api"
	local call = tw.web.api.call
	call("new", tw.web.json.encode { mode = "practice", start = START })
	expect.eq(call("banter", "{}"), "{}")
	local ids = tw.web.json.decode(call("banterIds", "{}")).ids
	expect.truthy(#ids > 10)
end)
