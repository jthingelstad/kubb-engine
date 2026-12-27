-- Baseball Kubb through the session (modes/baseball): whole games on the physics with the
-- computer and with people, the choice of a bat, snapshots, replay and rebuild, the view.
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local session, json, trust = tw.web.session, tw.web.json, tw.web.trust
local START = { year = 2026, month = 12, day = 21, hour = 12, min = 0 }

local function new(o)
	local out = { mode = "match", seed = 21, start = START, variant = "baseball", raising = "auto" }
	for k, v in pairs(o or {}) do out[k] = v end
	return session.new(out)
end

local function restored(s)
	return session.restore(s:snapshot(), nil, { strict = true, names = "check" })
end

local function togo(s, log)
	while s.phase == "togo" do
		for _, side in ipairs(s:togoOwed()) do
			local a = s:togoCpuAction(side)
			a.cpu = nil
			a = json.decode(json.encode(a))
			expect.truthy(s:apply(a).ok)
			if log then log[#log + 1] = { a = a, h = s:hash(), from = side == "A" and "m1" or "m2" } end
		end
	end
end

-- The contract's view (MODES.md "Baseball view"), whatever the state.
local PHASE = { lag = true, choose = true, place = true, play = true, throwoff = true, over = true }
local function checkView(s)
	-- as a client reads it: through JSON
	local v = json.decode(json.encode(s:need()), true).variant
	expect.eq(v.id, "baseball"); expect.eq(v.name, "Baseball Kubb"); expect.eq(v.rev, 4)
	expect.truthy(PHASE[v.phase], v.phase)
	expect.truthy(v.away == "A" or v.away == "B")
	expect.truthy(v.inning >= 1 and v.inning <= 6 and v.strikes >= 0 and v.strikes <= 3)
	expect.eq(v.innings, 6); expect.eq(v.last, v.inning == 6)
	expect.eq(type(v.unlimited), "boolean"); expect.eq(type(v.batonsLeft), "number")
	for _, side in ipairs { "A", "B" } do
		expect.eq(#v.line[side].innings, 6)
		local sum = 0
		for _, n in ipairs(v.line[side].innings) do if n ~= json.null then sum = sum + n end end
		expect.eq(sum, v.line[side].R)
		expect.eq(v.box[side].runs, v.line[side].R); expect.eq(v.box[side].kings, v.line[side].K)
	end
	return v
end

test("baseball: two computers play a whole game; it restores, replays and rebuilds the same", function()
	local s = new { cpu = "both" }
	local start = s:snapshot()
	expect.eq(checkView(s).phase, "choose", "no person to throw for it: the first side chooses")
	local log, kinds, n = {}, {}, 0
	while s.phase ~= "over" do
		local b = n % 25 == 0 and restored(s) or nil
		local a = s:cpuAction()
		expect.truthy(s:apply(a).ok)
		n = n + 1
		assert(n < 1500, "a game that does not end")
		if b then b:apply(a) expect.eq(b:hash(), s:hash()) end
		log[n] = { a = a, h = s:hash() }
		for _, e in ipairs(checkView(s).events) do kinds[e.kind] = true end
	end
	expect.eq(log[1].a.act, "choose")
	for _, k in ipairs { "run", "strike", "field", "half", "final" } do expect.truthy(kinds[k], k) end
	local need = s:need()
	expect.eq(need.kind, "over"); expect.eq(need.file, nil); expect.truthy(need.title); expect.truthy(#need.lines >= 2)
	expect.eq(need.winner.winner, s.m.game.winner)
	expect.eq(restored(s):hash(), s:hash())
	local facts = tw.baseball.def.facts(s, s.m.game.winner)
	expect.eq(facts.result, "won"); expect.eq(facts.vsBot, "club")
	expect.eq(json.encode(tw.baseball.def.facts(restored(s), s.m.game.winner)), json.encode(facts))
	local info = tw.web.replay.new({ setup = session.setupOf(start), log = log, names = "check", checkCpu = true,
		h0 = session.fnv(start) }):finish()
	expect.truthy(not info.differs, "the replay agrees")
	expect.truthy(not info.forged, "every action is the computer's own")
end)

test("baseball: a person at bat first against the computer, through the ends of innings", function()
	for _, person in ipairs { "A", "B" } do
		local cpu = person == "A" and "B" or "A"
		local teams = { [person] = { name = "Alex", players = { { name = "Alex", key = "m1" } } },
			[cpu] = { players = { { cpu = true, level = "club" } } } }
		local s = new { cpu = { cpu }, teams = teams, seed = 5 }
		expect.eq(checkView(s).phase, "lag")
		togo(s)
		local need = s:need()
		expect.eq(need.kind, "variant")
		if need.side == person then
			expect.eq(need.cpu, false)
			expect.truthy(s:apply({ type = "variant", act = "choose", bat = "first" }).ok)
		else
			expect.eq(need.cpu, true)
			s:cpuPlay()
		end
		expect.eq(checkView(s).away, person, "the computer takes the last bat, the person the first")
		local r, batted = tw.autothrow.rng(9), {}
		for _ = 1, 400 do
			if s.phase == "over" or s:need().variant.inning > 2 then break end
			batted[s.setup.side] = true
			if s.setup.side == person then expect.truthy(s:apply(scriptedAction(s, r, 1)).ok) else s:cpuPlay() end
			checkView(s)
			expect.eq(restored(s):hash(), s:hash())
		end
		expect.truthy(batted.A and batted.B); expect.eq(s:need().variant.inning, 3)
	end
end)

test("baseball: two people choose, throw and resign; only the chooser chooses", function()
	local s = new { cpu = {}, teams = { A = { name = "Alex", players = { { name = "Alex", key = "m1" } } },
		B = { name = "Sam", players = { { name = "Sam", key = "m2" } } } } }
	local start, log = s:snapshot(), {}
	togo(s, log)
	local side = s:need().side
	local mine, theirs = side == "A" and "m1" or "m2", side == "A" and "m2" or "m1"
	local ctx = { host = "nobody" }
	local pick = { type = "variant", act = "choose", bat = "last" }
	expect.eq(checkView(s).chooser, side)
	expect.eq(trust.apply(s, pick, { from = theirs, ctx = ctx }).refused, "sender")
	expect.eq(s:apply({ type = "variant", act = "choose", bat = "third" }).ok, false)
	expect.truthy(trust.apply(s, pick, { from = mine, ctx = ctx, check = true }).ok)
	log[#log + 1] = { a = pick, h = s:hash(), from = mine }
	expect.truthy(s:need().side ~= side, "the other side bats first")
	expect.eq(s:need().setup.of, 6)
	local r = tw.autothrow.rng(4)
	for _ = 1, 8 do
		local from = s.setup.side == "A" and "m1" or "m2"
		local a = scriptedAction(s, r, 1)
		expect.truthy(s:apply(a).ok)
		log[#log + 1] = { a = a, h = s:hash(), from = from }
	end
	local _, out = trust.rebuild { start = start, log = log, ctx = ctx, check = false }
	expect.truthy(out.ok, out.why)
	local batting = s:need().side
	s:apply { type = "resign", side = batting }
	expect.eq(s:need().kind, "over"); expect.eq(checkView(s).how, "resigned")
	expect.truthy(s:need().winner.winner ~= batting)
	restored(s)
end)

test("baseball: a throw to go given up leaves the choice of bat to the other side", function()
	local s = new { cpu = {}, togoBlind = true, teams = { A = { name = "Alex", players = { { name = "Alex", key = "m1" } } },
		B = { name = "Sam", players = { { name = "Sam", key = "m2" } } } } }
	for side, c in pairs { A = "a", B = "b" } do
		expect.truthy(s:apply({ type = "togoCommit", side = side, round = 1, commit = c:rep(64) }).ok)
	end
	expect.truthy(trust.apply(s, { type = "togoForfeit", side = "A", round = 1 }, { from = "m1", ctx = { host = "m2" } }).ok)
	expect.eq(s:need().kind, "variant"); expect.eq(s:need().side, "B")
	expect.eq(checkView(s).chooser, "B")
	restored(s)
	expect.truthy(s:apply({ type = "variant", act = "choose", bat = "last" }).ok)
	expect.eq(s:need().side, "A")
end)

test("baseball: a kubb left standing is placed by its defender, from either end, and by nobody else", function()
	local placed = {}
	for seed = 1, 12 do
		local s = new { cpu = {}, seed = seed, teams = { A = { name = "Alex", players = { { name = "Alex", key = "m1" } } },
			B = { name = "Sam", players = { { name = "Sam", key = "m2" } } } } }
		local start, log, ctx = s:snapshot(), {}, { host = "nobody" }
		togo(s, log)
		local pick = { type = "variant", act = "choose", bat = "last" }
		local who = s:need().side == "A" and "m1" or "m2"
		s:apply(pick) log[#log + 1] = { a = pick, h = s:hash(), from = who }
		local r = tw.autothrow.rng(seed)
		for _ = 1, 60 do
			local n = s:need()
			if n.kind == "over" or (placed.A and placed.B) then break end
			local mine, theirs = n.side == "A" and "m1" or "m2", n.side == "A" and "m2" or "m1"
			local a
			if n.kind == "variant" then
				local p = checkView(s).place
				expect.eq(checkView(s).phase, "place"); expect.eq(p.side, n.side)
				-- as a client sends it: in the frame the view names
				a = { type = "variant", act = "place", kubb = p.kubb, x = p.free[1].x0, frame = n.variant.frame }
				expect.eq(trust.apply(s, a, { from = theirs, ctx = ctx }).refused, "sender")
				expect.eq(s:apply({ type = "variant", act = "place", kubb = p.kubb, x = 9, frame = "A" }).ok, false)
				expect.eq(restored(s):hash(), s:hash())
				expect.truthy(trust.apply(s, a, { from = mine, ctx = ctx, check = true }).ok)
				local k = s.m.game.kubbs[p.kubb]
				expect.eq(k.kind, "base"); expect.eq(k.half, n.side)
				expect.near(k.pose.x, n.variant.frame == "B" and -p.free[1].x0 or p.free[1].x0, 1e-9)
				placed[n.side] = true
			else
				a = scriptedAction(s, r, 1)
				expect.truthy(s:apply(a).ok)
			end
			log[#log + 1] = { a = a, h = s:hash(), from = mine }
		end
		local _, out = trust.rebuild { start = start, log = log, ctx = ctx, check = false }
		expect.truthy(out.ok, out.why)
		if placed.A and placed.B then break end
	end
	expect.truthy(placed.A and placed.B, "both ends placed one")
end)

-- (4.3.0) Teams of up to six a side, as Kubb's.
local function team(side, n, cpu)
	local ps = {}
	for i = 1, n do
		ps[i] = { name = side .. " player " .. i, key = not cpu and side .. i or nil, cpu = cpu, level = "pro" }
	end
	return { name = "Team " .. side, players = ps }
end

test("baseball: six a side, seven refused", function()
	local s = new { cpu = {}, teams = { A = team("A", 6), B = team("B", 6) } }
	expect.eq(#s.opts.teams.B.players, 6)
	local ok, why = pcall(new, { cpu = {}, teams = { A = team("A", 7), B = team("B", 1) } })
	expect.eq(ok, false)
	expect.truthy(tostring(why):find("a side", 1, true), tostring(why))
end)

test("baseball: teams play to the end, everyone throwing, and the log plays again", function()
	local s = new { cpu = {}, togo = true, teams = { A = team("A", 6, true), B = team("B", 2, true) } }
	local start = s:snapshot()
	local steps = s:cpuPlay { recordings = false }.steps
	expect.eq(s:need().kind, "over")
	local threw, t = {}, session.restore(start)
	for _, x in ipairs(steps) do
		if x.a.type == "throw" then
			local id = t:need().setup.thrower.id
			threw[id] = (threw[id] or 0) + 1
		end
		expect.truthy(t:apply(x.a).ok ~= false)
		expect.eq(t:hash(), x.h)
	end
	local n = 0
	for _ in pairs(threw) do n = n + 1 end
	expect.eq(n, 8, "everyone threw")
end)

test("baseball: a teammate may throw; the other side may not", function()
	local s = new { cpu = "B", teams = { A = team("A", 3), B = team("B", 1) } }
	togo(s)
	if s:need().side == "A" then s:apply { type = "variant", act = "choose", bat = "first" } end
	s:cpuPlay()
	expect.eq(s:need().side, "A"); expect.eq(s:need().kind, "throw")
	local a = scriptedAction(s, tw.autothrow.rng(9), 1)
	local o = function(from) return { from = from, ctx = { host = "nobody" } } end
	expect.eq(trust.apply(s, a, o "B1").refused, "sender")
	local r = trust.apply(s, a, o "A3")
	expect.truthy(r.ok, tostring(r.why))
end)
