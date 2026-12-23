-- The boundary a game mode is played through (4.0.0; core/modes, docs/MODES.md), with the
-- tests' own mode (testmode.lua): options, start, choice, action, computer, end, snapshot,
-- replay, rebuild and the name check. Kubb without one is the golden check's to hold.
import "session/api"
import "tests/lua/session/helpers"
import "tests/lua/session/testmode"
import "tests/lua/session/testgames"
tw.web.session.useTune("pointer")
local session, json, trust = tw.web.session, tw.web.json, tw.web.trust
local START = { year = 2026, month = 12, day = 21, hour = 12, min = 0 }

local function opts(o)
	local out = { mode = "match", seed = 77, start = START, variant = "tally", cpu = "both", maxTurns = 8 }
	for k, v in pairs(o or {}) do out[k] = v end
	return out
end
local function people(o)
	o = o or {}
	o.cpu = o.cpu or {}
	o.teams = { A = { name = "Alex", players = { { name = "Alex", key = "m1" } } },
		B = { name = "Sam", players = { { name = "Sam", key = "m2" } } } }
	return opts(o)
end
local function refused(fn, words)
	local ok, why = pcall(fn)
	expect.truthy(not ok, "refused")
	expect.truthy(tostring(why):find(words, 1, true), "says " .. words .. ": " .. tostring(why))
end
-- Both batons to go, as the computer would throw them.
local function togo(s, log)
	while s.phase == "togo" do
		for _, side in ipairs(s:togoOwed()) do
			local a = s:togoCpuAction(side)
			a.cpu = nil
			a = json.decode(json.encode(a))
			local r = s:apply(a)
			expect.truthy(r.ok, r.why)
			if log then log[#log + 1] = { a = a, h = s:hash(), from = side == "A" and "m1" or "m2" } end
		end
	end
end

test("a Kubb match names no mode", function()
	local s = session.new { mode = "match", seed = 1, start = START, cpu = "both" }
	expect.truthy(not s:snapshot():find("variant", 1, true))
	expect.eq(s:need().variant, nil)
	expect.eq(s:apply({ type = "variant", act = "buy" }).ok, false)
end)

test("the engine lists its modes", function()
	local r = json.decode(tw.web.api.call("modes", "{}"))
	local found
	for _, d in ipairs((r.value or r).modes) do if d.id == "tally" then found = d end end
	expect.truthy(found, "listed")
	expect.eq(found.rev, 3)
	expect.eq(found.preview, true)
end)

test("the options: the mode's own kept, Kubb's dropped, others refused", function()
	local s = session.new(opts { variantOptions = { target = 9 }, stacking = true, wind = "strong" })
	expect.eq(s.opts.variantOptions.target, 9)
	expect.eq(s.opts.variantRev, 3)
	expect.eq(s.opts.stacking, nil)
	expect.eq(s.opts.wind, "off")
	expect.eq(s.opts.scene, "abacus")
	expect.eq(s.opts.surface, "grass")
	expect.eq(s.opts.set, "beads")
	refused(function() session.new(opts { variantOptions = { target = 0 } }) end, "1 to 50")
	refused(function() session.new(opts { variant = "nosuch" }) end, "does not have")
	refused(function() session.new(opts { variantRev = 2 }) end, "still changing")
	refused(function() session.new(opts { teams = matchTeams(2, 1) }) end, "1 a side")
end)

test("a scene belongs to one mode", function()
	local s = session.new(opts { scene = "ledger" })
	expect.eq(s.opts.scene, "ledger")
	expect.eq(s.opts.surface, "sand")
	expect.eq(session.restore(s:snapshot(), nil, { strict = true, names = "check" }):view().scene, "ledger")
	refused(function() session.new(opts { scene = "beach" }) end, "belongs to another game")
	refused(function() session.new { mode = "match", seed = 1, start = START, scene = "ledger" } end, "belongs to another game")
	refused(function() session.new(session.sceneOptions { mode = "match", scene = "ledger" }) end, "belongs to another game")
	local d = json.decode(session.new { mode = "match", seed = 1, start = START, cpu = "both" }:snapshot())
	d.opts.scene = "ledger"
	refused(function() session.restore(d) end, "belongs to another game")
	for _, e in ipairs(tw.scenes.list) do expect.truthy(e.mode == nil, "the list is Kubb's") end
end)

test("computers play a whole match, and it restores and replays to the same hashes", function()
	local o = opts { maxTurns = 40 }
	local s = session.new(o)
	local start = s:snapshot()
	expect.eq(s:need().kind, "variant")
	expect.eq(s:need().cpu, true)
	local r = s:cpuPlay()
	expect.eq(s.phase, "over")
	local acts = {}
	local log = {}
	for i, st in ipairs(r.steps) do
		if st.a.type == "variant" then acts[st.a.act] = (acts[st.a.act] or 0) + 1 end
		log[i] = { a = st.a, h = st.h }
	end
	expect.eq(acts.choose, 1)
	expect.truthy((acts.buy or 0) > 0, "the computer bought")
	local n = s:need()
	expect.eq(n.kind, "over")
	expect.eq(n.file, nil)
	expect.eq(n.how, "Reached the target")
	expect.eq(n.title, "Tally")
	expect.eq(#n.lines, 2)
	expect.eq(n.winner.winner, s.m.game.winner)
	expect.eq(n.variant.name, "Tally")
	expect.eq(s:sheet(), nil)
	expect.eq(session.restore(s:snapshot(), nil, { strict = true, names = "check" }):hash(), s:hash())
	-- the start from its options, and the log through a replay and a rebuild
	expect.truthy(session.startCheck(start))
	for _, from in ipairs { { setup = session.setupOf(start) }, { start = start } } do
		from.log, from.names, from.checkCpu, from.h0 = log, "check", true, session.fnv(start)
		local info = tw.web.replay.new(from):finish()
		expect.truthy(not info.differs, "the replay agrees")
		expect.truthy(not info.forged, "every action is the computer's own")
	end
	for _, e in ipairs(log) do e.from = "m1" end
	local _, out = trust.rebuild { start = start, log = log, ctx = { host = "m1" } }
	expect.truthy(out.ok, out.why)
	-- a computer that keeps its point, or takes an action it would not, is found out
	local forged = { log[1], { a = { type = "variant", act = "buy" }, from = "m1" } }
	expect.truthy(not select(2, trust.rebuild { start = start, log = forged, ctx = { host = "m1" } }).ok)
	local x = session.restore(start)
	local pick = json.decode(json.encode(log[1].a))
	pick.throw = pick.throw == "first" and "last" or "first"
	expect.eq(trust.apply(x, pick, { from = "m1", ctx = { host = "m1" }, check = true }).refused, "computer")
end)

test("a snapshot at every step restores to the same match", function()
	local s = session.new(opts { maxTurns = 4 })
	while s.phase ~= "over" do
		local b = session.restore(s:snapshot(), nil, { strict = true, names = "check" })
		expect.eq(b:hash(), s:hash())
		expect.eq(b.phase, s.phase)
		local a = s:cpuAction()
		expect.truthy(s:apply(a).ok)
		expect.truthy(b:apply(a).ok)
		expect.eq(b:hash(), s:hash())
	end
end)

test("two people: the throw to go, the choice, a purchase, and who may act", function()
	local s = session.new(people {})
	local start = s:snapshot()
	expect.eq(s:need().kind, "togo")
	local log = {}
	togo(s, log)
	local n = s:need()
	expect.eq(n.kind, "variant")
	expect.eq(n.variant.phase, "choose")
	expect.eq(n.cpu, false)
	expect.eq(session.restore(s:snapshot(), nil, { strict = true, names = "check" }):need().side, n.side)
	local mine, theirs = n.side == "A" and "m1" or "m2", n.side == "A" and "m2" or "m1"
	local ctx = { host = "nobody" }
	local h = s:hash()
	expect.eq(trust.apply(s, { type = "variant", act = "choose", throw = "last" }, { from = theirs, ctx = ctx }).refused, "sender")
	expect.eq(s:apply({ type = "variant", act = "choose", throw = "never" }).ok, false)
	expect.eq(s:hash(), h, "a refusal changes nothing")
	local pick = { type = "variant", act = "choose", throw = "last" }
	expect.truthy(trust.apply(s, pick, { from = mine, ctx = ctx, check = true }).ok)
	log[#log + 1] = { a = pick, h = s:hash(), from = mine }
	expect.eq(s:need().kind, "throw")
	expect.eq(s:need().side, n.side == "A" and "B" or "A")
	-- buying keeps this client's aim, and a client that never aimed has the same hash
	s.m.game.variant.points = { A = 3, B = 3 }
	local b = session.restore(s:snapshot())
	s:setStance(0.4, 0)
	s:setTarget(0.5, 7.5)
	local x, tx = s.ts.playerX, s.ts.markerX
	expect.truthy(s:apply({ type = "variant", act = "buy" }).ok)
	expect.truthy(b:apply({ type = "variant", act = "buy" }).ok)
	expect.eq(s:hash(), b:hash())
	expect.near(s.ts.playerX, x, 1e-12)
	expect.near(s.ts.markerX, tx, 1e-12)
	expect.eq(s:need().setup.of, 3)
	expect.eq(s:apply({ type = "variant", act = "buy" }).why, "one a turn")
	local _, out = trust.rebuild { start = start, log = log, ctx = ctx, check = false }
	expect.truthy(out.ok, out.why)
end)

test("a watched computer acts one action a frame, as cpuPlay does", function()
	local s, f = session.new(opts { maxTurns = 3 }), session.new(opts { maxTurns = 3 })
	local steps = s:cpuPlay().steps
	for i = 1, #steps do
		local a = cpuThrow(f).action
		expect.eq(json.encode(a), json.encode(steps[i].a))
		expect.eq(f:hash(), steps[i].h)
	end
	expect.eq(f.phase, "over")
end)

test("a snapshot no mode here writes is refused", function()
	local s = session.new(opts {})
	local function with(fn, words)
		local d = json.decode(s:snapshot())
		fn(d)
		refused(function() session.restore(d, nil, { strict = true, names = "check" }) end, words)
	end
	with(function(d) d.save.game.variant.rev, d.opts.variantRev = 2, 2 end, "still changing")
	with(function(d) d.save.game.variant.id, d.opts.variant = "other", "other" end, "does not have")
	with(function(d) d.save.game.variant = nil end, "not of one mode")
	with(function(d) d.opts.variant = nil end, "not of one mode")
	with(function(d) d.save.game.variant.points.A = "x" end, "no points")
	with(function(d) d.save.game.variant.points = nil end, "not a game of this mode")
	with(function(d) d.save.game.variant.wait = "C" end, "waits for no side")
	with(function(d) d.save.game.variant.phase = "a rude word" end, "names not allowed")
end)

test("modeFacts plays a finished game again and gives each seat's facts", function()
	local s = session.new(opts { maxTurns = 3 })
	local start, log = s:snapshot(), {}
	for _, x in ipairs(s:cpuPlay().steps) do log[#log + 1] = { a = x.a, h = x.h } end
	local function facts(a)
		return json.decode(kubbCall("modeFacts", json.encode(a)))
	end
	local r = facts { start = start, log = log }
	expect.truthy(r.ok, r.why)
	expect.eq(r.variant, "tally")
	expect.eq(r.rev, 3)
	expect.eq(r.seats.A.points, s.m.game.variant.points.A)
	expect.eq(r.seats.B.result, s.m.game.winner == "B" and "won" or "lost")
	expect.eq(facts({ start = start, log = log, snap = s:snapshot(), verify = true }).ok, true)
	expect.eq(facts({ start = start, log = log, snap = start, verify = true }).step, "snap")
	log[#log] = nil
	expect.eq(facts({ start = start, log = log }).why, "the match is not over")
	local k = session.new { mode = "match", cpu = "both", seed = 5, maxTurns = 1 }
	expect.eq(facts({ start = k:snapshot(), log = {} }).why, "modeFacts: not a game mode's match")
end)

test("a mode of several games plays the one named, or its first", function()
	local function new(o)
		return session.new(opts { variant = "duo", game = o.game, variantOptions = o.variantOptions })
	end
	local a, b = new {}, new { game = "few", variantOptions = { goal = 4 } }
	expect.eq(a.opts.game, "first")
	expect.eq(a.opts.variantOptions, nil)
	expect.eq(a:need().variant.goal, 1)
	expect.eq(b:need().variant.goal, 4)
	expect.eq(b:need().variant.gameName, "First few")
	refused(function() new { game = "other" } end, "a game of Duo this version does not have")
	refused(function() session.new(opts { game = "first" }) end, "does not have")
	refused(function() new { game = "few", variantOptions = { goal = 1 } } end, "2 to 9")
	b:cpuPlay()
	expect.eq(b.phase, "over")
	expect.eq(b.m.game.how, "enough")
	expect.eq(session.restore(b:snapshot(), nil, { strict = true, names = "check" }):hash(), b:hash())
	local function with(fn, words)
		local d = json.decode(b:snapshot())
		fn(d)
		refused(function() session.restore(d, nil, { strict = true, names = "check" }) end, words)
	end
	with(function(d) d.opts.game = "first" end, "not of one mode")
	with(function(d) d.opts.game, d.save.game.variant.game = nil, nil end, "which of the mode's")
	with(function(d) d.opts.game, d.save.game.variant.game = "other", "other" end, "does not have")
	for _, m in ipairs(tw.modes.offered()) do
		if m.id == "duo" then
			expect.eq(m.games[2].id, "few")
			expect.eq(m.games[2].play, "turns")
		else expect.eq(m.games ~= nil, tw.modes.get(m.id).games ~= nil, m.id .. ": games listed when it has them") end
	end
end)

test("a game has one version, and one answer to whether it can be played", function()
	local modes = tw.modes
	expect.eq(modes.version(modes.get("tally")), "3")
	local many = modes.get("speed", "many")
	expect.eq(modes.version(many), many.rev .. "." .. many.rules)
	expect.eq(modes.version(modes.get("speed", "kingrace")), tostring(many.rev))
	local function why(id, o, made) return modes.versionRefusal(id, o, made) end
	expect.eq(why("tally"), nil, "a new match need name no number")
	expect.eq(why("tally", { rev = 3 }, true), nil)
	expect.eq(select(2, why("tally", {}, true)), "rules", "a game there is names its own")
	expect.eq(select(2, why("tally", { rev = 2 })), "rules")
	expect.eq(select(2, why("tally", { rev = 3, rules = 1 }, true)), "rules", "a number the game does not have")
	expect.eq(why("speed", { game = "many" }), nil)
	expect.eq(why("speed", { game = "many", rev = many.rev, rules = many.rules }, true), nil)
	expect.eq(select(2, why("speed", { game = "many", rev = many.rev }, true)), "rules")
	expect.eq(select(2, why("speed", { game = "many", rev = many.rev, rules = many.rules + 1 }, true)), "rules")
	expect.truthy(why("speed", { game = "nosuch" }):find("does not have", 1, true))
	expect.truthy(why("nosuch"):find("does not have", 1, true))
	expect.truthy(why("baseball", { options = { innings = 99 } }):find("options", 1, true))
end)
