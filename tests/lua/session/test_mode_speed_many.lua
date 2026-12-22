-- Speed Kubb's second game, `many` (modes/speed/many.lua; docs/notes/races.md "Kubb 99"): up
-- to eight lanes, and the kubbs a lane knocks down land on its rivals. A whole game of
-- eight computers; every order of its log gives one hash; the snapshot stays well inside
-- the pitch's 64 KB; a throw's `to` and `got` are held to their bounds; two people and the
-- computer on a shared pitch; a forged record is refused; King Race is as it was.
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local session, json, trust = tw.web.session, tw.web.json, tw.web.trust
local START = { year = 2026, month = 12, day = 21, hour = 12, min = 0 }
local MANY = tw.speedMany

local function bots(n, level)
	local out = {}
	for i = 1, n do out[i] = { name = "Bot " .. string.char(64 + i), level = level or "beginner", cpu = true } end
	return out
end

local function many(players, seed)
	return session.new { mode = "match", variant = "speed", scene = "speedway", seed = seed or 3, start = START,
		game = "many",
		teams = { A = { name = players[1].name, players = { { name = players[1].name } } },
			B = { name = players[2].name, players = { { name = players[2].name } } } },
		variantOptions = { players = players } }
end

-- One whole game of eight computers, kept for the tests below (a few seconds of physics).
local GAME
local function game()
	if GAME then return GAME end
	local r = many(bots(8), 3)
	local start = r:snapshot()
	local steps = r:cpuPlay {}.steps
	local log, maxSnap = {}, 0
	for _, st in ipairs(steps) do log[#log + 1] = st.a end
	GAME = { r = r, start = start, steps = steps, log = log }
	return GAME
end

test("many is Speed Kubb's second game: two to eight lanes, its name in one place", function()
	local r = many(bots(8))
	expect.eq(r.race.game, "many")
	expect.eq(#r.race.lanes, 8)
	local v = r:need().variant
	expect.eq(v.game, "many")
	expect.eq(v.many.name, MANY.name)
	expect.eq(v.many.pressure, 1)
	expect.eq(v.many.pressureNext, MANY.RULES.pressureFrom)
	expect.eq(v.lanes.C.cracks, 0)
	expect.eq(v.lanes.C.incoming, 0)
	local def = tw.modes.get("speed", "many")
	expect.eq(def.gameName, MANY.name)
	-- two lanes is a race too; nine is not
	expect.eq(#many(bots(2)).race.lanes, 2)
	local ok = pcall(many, bots(9))
	expect.eq(ok, false, "nine lanes refused")
	-- King Race is as it was: its records carry nothing of this game
	local kr = session.new { mode = "match", variant = "speed", scene = "speedway", seed = 3, start = START,
		teams = { A = { name = "Alex", players = { { name = "Alex", level = "pro", cpu = true } } },
			B = { name = "Sam", players = { { name = "Sam", level = "pro", cpu = true } } } } }
	expect.eq(kr.race.game, "kingrace")
	expect.eq(kr.race.rec.A.cracks, nil)
	expect.eq(kr.race.rec.A.hits, nil)
	expect.eq(kr:need().variant.many, nil)
end)

test("the pressure: x1, then x2 from 90 s and one more every minute", function()
	expect.eq(MANY.pressure(0), 1)
	expect.eq(MANY.pressure(89999), 1)
	expect.eq(MANY.pressure(90000), 2)
	expect.eq(MANY.pressure(149999), 2)
	expect.eq(MANY.pressure(150000), 3)
	expect.eq(MANY.pressure(270000), 5)
end)

test("eight computers play a whole game: the last one in wins, by the rules", function()
	local g = game()
	local r = g.r
	expect.eq(r.race.phase, "over")
	expect.eq(r.race.how, "last")
	local winner = r.race.winner
	expect.truthy(winner, "a winner")
	local seen, outs = {}, 0
	for _, st in ipairs(g.steps) do
		-- (events of each action, by replaying them in order)
	end
	local x = session.restore(g.start)
	local shown, throws = 0, 0
	for _, a in ipairs(g.log) do
		local res = x:apply(json.decode(json.encode(a)))
		expect.truthy(res.ok, "taken: " .. tostring(res.why))
		for _, e in ipairs(x.events or {}) do seen[e.kind] = (seen[e.kind] or 0) + 1 end
		if a.type == "throw" then
			throws = throws + 1
			-- the throw just made still plays back, whatever the race did to its lane after
			if x:showAt(0.2, a.lane) then shown = shown + 1 end
			-- a kubb standing is never also lying in the debris
			local s = x.lanes[a.lane]
			local lying = {}
			for _, e in ipairs(s.m.debris.list) do lying[e.id] = true end
			for _, k in ipairs(s.m.game:baseKubbs("B")) do
				expect.truthy(not lying[k.id], a.lane .. ": " .. k.id .. " stands and lies")
			end
		end
	end
	expect.eq(shown, throws, "every throw plays back")
	for _, k in ipairs { "attack", "land", "cancel", "cracked" } do
		expect.truthy((seen[k] or 0) > 0, "a " .. k .. " event")
	end
	for _, L in ipairs(r.race.lanes) do
		local rec = r.race.rec[L]
		if L == winner then
			expect.eq(rec.out, nil, "the winner is in")
		else
			expect.truthy(rec.out == "cracked" or rec.out == "early", L .. " is out")
			if rec.out == "cracked" then expect.eq(rec.cracks, MANY.RULES.cracksOut) end
			outs = outs + 1
		end
		expect.truthy(rec.got >= rec.cancelled + rec.landed, "never more taken than got")
		expect.truthy(rec.got <= MANY.dueTo(r, L, rec.clock), "never got more than was sent to it by then")
	end
	expect.eq(outs, 7)
	expect.eq(MANY.gotProblem(r), nil)
	-- every kubb sent went to another lane
	for _, L in ipairs(r.race.lanes) do
		for to, at, n in MANY.eachHit(r.race.rec[L]) do
			expect.truthy(to ~= L and r.race.rec[to] and n >= 1 and at > 0)
		end
	end
	local lines = r:need().lines
	expect.eq(#lines, 8)
	expect.truthy(lines[1]:find("last one in"), lines[1])
	-- the view says who put whom out
	local v = r:need().variant
	local ko = 0
	for _, L in ipairs(r.race.lanes) do ko = ko + v.lanes[L].ko end
	expect.truthy(ko > 0, "some lane put another out")
	-- when each went out, and every place from 1 to 8 (lanes out together share one)
	local places = {}
	for _, L in ipairs(r.race.lanes) do
		local lv, rec = v.lanes[L], r.race.rec[L]
		expect.eq(lv.outAt, rec.outAt)
		expect.truthy(lv.place, L .. " has a place")
		places[#places + 1] = { L = L, p = lv.place, at = rec.outAt or math.huge }
	end
	expect.eq(v.lanes[r.race.winner].place, 1)
	table.sort(places, function(x, y) return x.p < y.p end)
	for i = 2, #places do
		expect.truthy(places[i].at <= places[i - 1].at, "a later place went out no later")
		expect.truthy(places[i].p > places[i - 1].p or places[i].at == places[i - 1].at, "a shared place is a shared moment")
	end
	expect.truthy(places[#places].p <= 8)
end)

test("every order of the log gives one hash, and the snapshot stays well inside 64 KB", function()
	local g = game()
	local want = g.r:hash()
	local by, order = {}, {}
	for _, a in ipairs(g.log) do
		local L = a.lane or "z"
		if not by[L] then by[L] = {}; order[#order + 1] = L end
		by[L][#by[L] + 1] = a
	end
	local function play(list)
		local x = session.restore(g.start)
		local most = 0
		for _, a in ipairs(list) do
			local res = x:apply(json.decode(json.encode(a)))
			expect.truthy(res.ok, "taken: " .. tostring(res.why))
			local n = #x:snapshot()
			if n > most then most = n end
		end
		return x, most
	end
	-- the lanes one after another, last lane first
	local rev = {}
	for i = #order, 1, -1 do
		if order[i] ~= "z" then for _, a in ipairs(by[order[i]]) do rev[#rev + 1] = a end end
	end
	for _, a in ipairs(by.z or {}) do rev[#rev + 1] = a end
	local x, most = play(rev)
	expect.eq(x:hash(), want, "lanes one after another")
	-- interleaved at random, each lane in its own order
	local rng = tw.autothrow.rng(77)
	local at, mixed = {}, {}
	for _, L in ipairs(order) do at[L] = 1 end
	while true do
		local live = {}
		for _, L in ipairs(order) do if at[L] <= #by[L] and L ~= "z" then live[#live + 1] = L end end
		if #live == 0 then break end
		local L = live[math.floor(rng.next() * #live) + 1]
		mixed[#mixed + 1] = by[L][at[L]]
		at[L] = at[L] + 1
	end
	for _, a in ipairs(by.z or {}) do mixed[#mixed + 1] = a end
	local y, most2 = play(mixed)
	expect.eq(y:hash(), want, "interleaved")
	-- in log order, the biggest snapshot of the game
	local _, most3 = play(g.log)
	local biggest = math.max(most, most2, most3)
	expect.truthy(biggest < 50000, "the snapshot at most " .. biggest .. " bytes")
	-- saved and restored halfway, the same end
	local half = session.restore(g.start)
	for i = 1, #g.log // 2 do expect.truthy(half:apply(g.log[i]).ok) end
	local back = session.restore(half:snapshot())
	expect.eq(back:hash(), half:hash())
	for i = #g.log // 2 + 1, #g.log do expect.truthy(back:apply(g.log[i]).ok) end
	expect.eq(back:hash(), want, "restored halfway")
end)

test("a throw's to and got are held to their bounds; a refused one changes nothing", function()
	local g = game()
	local x = session.restore(g.start)
	-- play to the first throw that carries some kubbs taken
	local i = 1
	while i <= #g.log and not (g.log[i].type == "throw" and (g.log[i].got or 0) > 0) do
		expect.truthy(x:apply(g.log[i]).ok)
		i = i + 1
	end
	local a = g.log[i]
	expect.truthy(a and a.got > 0, "a throw that took kubbs")
	local h = x:hash()
	local function bad(f, why)
		local b = json.decode(json.encode(a))
		f(b)
		local res = x:apply(b)
		expect.eq(res.ok, false, why)
		expect.eq(x:hash(), h, why .. ": nothing changed")
	end
	bad(function(b) b.got = x.race.rec[a.lane].got - 1 end, "fewer taken than before")
	bad(function(b) b.got = nil end, "no got")
	bad(function(b) b.got = 1.5 end, "half a kubb")
	bad(function(b) b.to = a.lane end, "to its own lane")
	bad(function(b) b.to = "Q" end, "to no lane")
	bad(function(b) b.to = nil end, "no rival named while rivals are in")
	expect.truthy(x:apply(a).ok, "the real one is taken")
end)

test("a forged record is refused on restore", function()
	local g = game()
	local d = json.decode(g.r:snapshot())
	local function refused(f, why)
		local e = json.decode(json.encode(d))
		f(e)
		local ok = pcall(session.restore, json.encode(e))
		expect.eq(ok, false, why)
	end
	local L
	for _, K in ipairs(d.race.lanes) do if d.race.rec[K].out == "cracked" then L = K end end
	expect.truthy(L, "a cracked lane")
	refused(function(e) e.race.rec[L].cracks = 2 end, "cracked with two cracks")
	refused(function(e) e.race.rec[L].cracks = 9 end, "nine cracks")
	refused(function(e) e.race.rec[L].landed = e.race.rec[L].got + 1 end, "more landed than got")
	refused(function(e) e.race.rec[L].hits[1] = L end, "a kubb sent to itself")
	refused(function(e) e.race.rec[L].sent = e.race.rec[L].sent + 1 end, "sent is not its hits")
	refused(function(e) e.race.rec[L].hits[#e.race.rec[L].hits + 1] = "A" end, "a hit cut short")
	refused(function(e) e.race.rec[L].clears = nil end, "a field missing")
	expect.truthy(pcall(session.restore, json.encode(d)), "the real one restores")
end)

test("two people and two computers share a pitch, throwing at once, and it replays", function()
	local players = { { name = "Alex", key = "m1" }, { name = "Sam", key = "m2" },
		{ name = "Beginner Bot", level = "beginner", cpu = true }, { name = "Club Bot", level = "club", cpu = true } }
	local a = many(players, 11)
	local start = a:snapshot()
	local b = session.restore(start, nil, { strict = true })
	a:setControl { lanes = { "A", "C", "D" }, cpu = true, me = "m1" }
	b:setControl { lanes = { "B" }, cpu = false, me = "m2" }
	expect.eq(a.mine, "A")
	expect.eq(b.mine, "B")
	local ctx = { host = "m1", teams = { A = { "m1" }, B = { "m2" } }, connected = { "m1", "m2" } }
	local clients = { { s = a, id = "m1", L = "A", n = 0 }, { s = b, id = "m2", L = "B", n = 0 } }
	local function armsFor(s, short)
		local sol = s.ts.sol
		local back = (sol.powerLo + sol.powerHi) / 2 * (short and 0.7 or 1)
		local arms = { 0, -5 }
		local function sweep(from, to, dps)
			local step = (to > from and 1 or -1) * dps / 60
			local x = from
			while x ~= to do
				x = x + step
				if (step > 0 and x > to) or (step < 0 and x < to) then x = to end
				arms[#arms + 1] = x
			end
		end
		sweep(-5, -back, 400)
		sweep(-back, sol.release, 2400)
		for _ = 1, 8 do arms[#arms + 1] = sol.release end
		return arms
	end
	local log, carried = {}, 0
	local frame = 0
	while a.race.phase ~= "over" and frame < 60 * 600 do
		frame = frame + 1
		local now = math.floor(frame * 1000 / 60)
		for k, c in ipairs(clients) do
			local o = clients[3 - k]
			local need = c.s:need()
			local arm
			if need.kind == "throw" and now >= c.s.race.rec[c.L].known then
				if not c.arms then c.n = c.n + 1; c.arms, c.at = armsFor(c.s, c.n % 3 == 2), 1 end
				arm = c.arms[c.at]
				c.at = math.min(c.at + 1, #c.arms)
			end
			local out = c.s:frame { dt = 1 / 60, now = now, arm = arm }
			for _, act in ipairs(out.actions) do
				if act.type == "throw" and act.lane == c.L then
					c.arms = nil
					expect.truthy(act.got ~= nil, "a person's throw carries got")
					if act.to then carried = carried + 1 end
				end
				act = json.decode(json.encode(act))
				local t = trust.apply(o.s, act, { from = c.id, ctx = ctx, check = true })
				expect.truthy(t.ok, "the other client takes it: " .. tostring(t.why))
				log[#log + 1] = { a = act, from = c.id }
			end
		end
		expect.eq(a:hash(), b:hash())
		if a:hash() ~= b:hash() then break end
	end
	expect.eq(a.race.phase, "over")
	expect.truthy(carried > 0, "the people's throws name a rival")
	local r = tw.web.replay.new { start = start, log = log, checkCpu = true, checkThrows = true }
	local info = r:finish()
	expect.truthy(info.over and not info.differs and not info.forged and not info.outOfBounds, "the replay agrees")
	expect.eq(r.s:hash(), a:hash())
	expect.eq(MANY.gotProblem(r.s), nil)
	local f = tw.web.badgefacts.ofMode { start = start, log = log, snap = a:snapshot(), verify = true }
	expect.truthy(f.ok, tostring(f.why or f.step))
	expect.eq(f.winner, a.race.winner)
end)

test("a got more than was sent by then passes live bounds but fails the replay's check", function()
	local g = game()
	-- the first computer throw after some kubbs were sent to its lane: claim five more
	local x = session.restore(g.start)
	local forgedLog, at = {}, nil
	for i, a in ipairs(g.log) do
		local b = json.decode(json.encode(a))
		if not at and b.type == "throw" and MANY.dueTo(x, b.lane, b.t) > 0 then
			b.got = MANY.dueTo(x, b.lane, b.t) + 5
			at = i
			expect.eq(x:raceCheck(b).ok, false, "the check catches it")
		end
		forgedLog[#forgedLog + 1] = { a = b, from = "host" }
		if not x:apply(b).ok then break end
	end
	expect.truthy(at, "a throw to forge")
	local r = tw.web.replay.new { start = g.start, log = forgedLog, checkCpu = true }
	local info = r:finish()
	expect.truthy(info.forged, "the replay marks it")
	expect.eq(info.forgedAt, at - 1)
	-- the real log passes
	local real = {}
	for i, a in ipairs(g.log) do real[i] = { a = a, from = "host" } end
	local ok = tw.web.replay.new { start = g.start, log = real, checkCpu = true }:finish()
	expect.truthy(not ok.forged and not ok.outOfBounds, "the real one passes")
end)

test("at the limit lanes still in rank and tie on cracks, then kubbs down", function()
	local r = many(bots(3))
	local rs = r.race
	rs.rec.A.cracks, rs.rec.B.cracks, rs.rec.C.cracks = 0, 1, 2
	rs.rec.A.down, rs.rec.B.down, rs.rec.C.down = 0, 0, 0
	local o = r:_order()
	expect.eq(o[1], "A")
	expect.eq(r:_tie(o), false, "fewer cracks wins")
	rs.rec.B.cracks, rs.rec.B.down, rs.rec.B.splits = 0, 0, { 5000 }
	rs.rec.A.splits = { 9000 }
	expect.eq(r:_tie(r:_order()), true, "the same cracks and kubbs down: a dead heat, whatever the splits")
	rs.rec.B.down = 2
	expect.eq(r:_order()[1], "B", "more kubbs down: fewer standing")
	expect.eq(r:_tie(r:_order()), false)
end)

test("at the end a got is no less than the kubbs due 20 s before; a live peer never asks", function()
	-- a host that plays its computers, but has lane C claim never to hear of a kubb
	local x = many(bots(8), 3)
	local start = x:snapshot()
	local log, at = {}, nil
	for _ = 1, 2000 do
		local best
		for _, L in ipairs(x.race.lanes) do
			local a = x:cpuNext(L)
			if a and (not best or a.t < best.t) then best = a end
		end
		if not best then break end
		if best.type == "throw" and best.lane == "C" then
			best.got = x.race.rec.C.got
			if MANY.dueTo(x, "C", best.t - MANY.RULES.lag) > best.got then
				at = #log + 1
				expect.truthy(x:raceCheck(best).ok, "a live peer takes it")
				local r = x:raceCheck(best, true)
				expect.eq(r.ok, false, "the end check does not")
				expect.truthy(r.why:find("20 s"), r.why)
			end
		end
		log[#log + 1] = { a = best, from = "host" }
		expect.truthy(x:apply(best).ok, "a live peer applies it")
		if at then break end
	end
	expect.truthy(at, "lane C fell 20 s behind its kubbs")
	local info = tw.web.replay.new { start = start, log = log, checkCpu = true }:finish()
	expect.truthy(info.forged, "the replay marks it")
	expect.eq(info.forgedAt, at - 1) -- counted from 0
	expect.truthy(info.forgedWhy:find("20 s"), info.forgedWhy)
end)

-- One person and three computers; the person leaves at 1 s, so only computers are left.
local function aloneWithComputers(game)
	local p = { { name = "Alex" } }
	for i = 2, 4 do p[i] = { name = "Bot " .. i, level = "beginner", cpu = true } end
	local r = session.new { mode = "match", variant = "speed", scene = "speedway", seed = 21, start = START,
		game = game,
		teams = { A = { name = "Alex", players = { { name = "Alex" } } }, B = { name = p[2].name, players = { { name = p[2].name } } } },
		variantOptions = { players = p } }
	r:setControl { lanes = { "A" }, cpu = true }
	return r
end

test("once every person is out the rest plays at once, in slices or not, to one log and hash", function()
	for _, game in ipairs { "many", "kingrace" } do
		local r = aloneWithComputers(game ~= "kingrace" and game or nil)
		expect.eq(r:need().variant.computersOnly, nil, game .. ": a person is racing")
		r:cpuPlay { now = 1000 }
		expect.truthy(r:apply { type = "variant", act = "leave", lane = "A", t = 1000 }.ok)
		expect.eq(r:need().variant.computersOnly, true, game .. ": only computers are left")
		local mid = r:snapshot()
		local final = r.race.limit + r.game.closeWait
		local function run(slice)
			local x = session.restore(mid)
			x:setControl { lanes = { "A" }, cpu = true }
			local acts, now = {}, 1000
			repeat
				now = math.min(final, now + slice)
				x:setClock(now)
				for _, st in ipairs(x:cpuPlay { now = now }.steps) do acts[#acts + 1] = json.encode(st.a) end
			until x.race.phase == "over" or now >= final
			return acts, x
		end
		local once, a = run(final)
		local tens = run(10000)
		local live, c = run(250)
		expect.eq(a.race.phase, "over", game .. ": over")
		expect.eq(c.race.phase, "over")
		-- every computer action the same, in the same order; the close's t is the slice's
		-- clock, as a live host's is its frame's
		local function noClose(list)
			local out = {}
			for _, s in ipairs(list) do if not s:find('"close"') then out[#out + 1] = s end end
			return out
		end
		expect.eq(table.concat(noClose(once), "\n"), table.concat(noClose(live), "\n"), game .. ": at once = live")
		expect.eq(table.concat(noClose(tens), "\n"), table.concat(noClose(live), "\n"), game .. ": slices = live")
		expect.eq(a.race.winner, c.race.winner)
		expect.eq(a.race.how, c.race.how)
		-- the same final state when the close comes at the same moment
		local x1, x2 = session.restore(mid), session.restore(mid)
		for _, s in ipairs(once) do x1:apply(json.decode(s)) end
		for _, s in ipairs(live) do
			local b = json.decode(s)
			if b.act == "close" then b = json.decode(once[#once]) end
			x2:apply(b)
		end
		expect.eq(x1:hash(), x2:hash(), game .. ": one final hash")
	end
end)

test("a person and seven computers named by botnames: the names check takes them; facts say cpu", function()
	local B = tw.botnames
	local p = { { name = "Alex" } }
	for i = 1, 7 do p[#p + 1] = { name = B.name("beginner", i), level = "beginner", cpu = true } end
	expect.eq(p[8].name, "Beginner Bot 7")
	local r = session.new { mode = "match", variant = "speed", scene = "speedway", seed = 5, start = START,
		game = "many",
		teams = { A = { name = "Alex", players = { { name = "Alex" } } }, B = { name = p[2].name, players = { { name = p[2].name } } } },
		variantOptions = { players = p } }
	r:setControl { lanes = { "A" }, cpu = true }
	local start = r:snapshot()
	local log = {}
	for _, st in ipairs(r:cpuPlay { now = 1000 }.steps) do log[#log + 1] = { a = st.a, from = "host" } end
	local leave = { type = "variant", act = "leave", lane = "A", t = 1000 }
	expect.truthy(r:apply(leave).ok)
	log[#log + 1] = { a = leave, from = "host" }
	for _, st in ipairs(r:cpuPlay {}.steps) do log[#log + 1] = { a = st.a, from = "host" } end
	expect.eq(r.race.phase, "over")
	local f = tw.web.badgefacts.ofMode { start = start, log = log, snap = r:snapshot(), verify = true }
	expect.truthy(f.ok, tostring(f.why or f.step))
	expect.eq(f.seats.A.cpu, nil, "the person's lane")
	for _, L in ipairs(r.race.lanes) do
		if L ~= "A" then expect.eq(f.seats[L].cpu, true, L) end
	end
end)
