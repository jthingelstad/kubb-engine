-- Kubb 99 on a shared pitch (4.1.4), from the lobby document to the end: three people on three
-- clients and five computers the host throws for, every client's hash equal after every action;
-- the host goes and the next one throws for the computers; a player goes and comes back to
-- their own lane; the log is played again and checked. And a player who does not come back.
import "session/api"
import "pitch/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local session, json, trust = tw.web.session, tw.web.json, tw.web.trust
local lobby, seats = tw.shared.lobby, tw.shared.seats
local START = { year = 2026, month = 12, day = 25, hour = 12, min = 0 }
local EIGHT = { table.unpack(lobby.LANES, 1, 8) }
local NAMES = { m1 = "Alex", m2 = "Sam", m3 = "Kim" }

local MEMBERS = {}
for i, id in ipairs { "m1", "m2", "m3" } do
	MEMBERS[i] = { id = id, connected = true, me = { name = NAMES[id], engine = tw.engine.version, features = lobby.features() } }
end

local function shared(seed)
	local d = lobby.setOptions(lobby.setPitch(nil, { variant = "speed" }), { game = "many" })
	d = lobby.joinTeam(lobby.joinTeam(lobby.joinTeam(d, "m1", "A"), "m2", "B"), "m3", "A")
	d = lobby.setOptions(d, { variantOptions = { level = "pro" } })
	local lu = lobby.lineup(d, MEMBERS)
	local setup = json.decode(json.encode(lobby.matchOptions(d, lu, seed, START)))
	local s = session.newFromSetup(setup)
	local start = s:snapshot()
	d = lobby.startMatch(d, { snap = start, hash = s:hash(), players = lu.players, cpu = lu.cpu, host = "m1",
		setup = setup, members = MEMBERS })
	return d, setup, start
end

-- a person's arm for one throw (test_mode_speed_many_pitch)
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

-- Three clients on one clock, one log. `gone(id, now)`: that client is off the pitch. At 40 s
-- each of the three leaves the race, and the host's client plays the computers' rest at once.
local function play(doc, start, gone)
	local ctx = { players = doc.match.players, cpu = json.null, host = "m1", connected = {} }
	local clients, log = {}, {}
	for i, m in ipairs(MEMBERS) do
		clients[i] = { id = m.id, s = session.restore(start, nil, { strict = true, names = "check" }), n = 0, at = 0 }
	end
	local threw, hosts, now = {}, {}, 0
	local function over() return #log > 0 and log[#log].over end
	for frame = 1, 60 * 620 do
		if over() then break end
		now = math.floor(frame * 1000 / 60)
		ctx.connected = {}
		for _, c in ipairs(clients) do
			c.here = not gone(c.id, now)
			if c.here then ctx.connected[#ctx.connected + 1] = c.id end
		end
		local ms = {}
		for i, c in ipairs(clients) do ms[i] = { id = c.id, connected = c.here } end
		ctx.host = seats.nextHost(ms, ctx.host) or ctx.host
		for _, c in ipairs(clients) do
			if c.here then
				-- what it missed comes first, each held to who may send it
				while c.at < #log do
					c.at = c.at + 1
					local e = log[c.at]
					local t = trust.apply(c.s, e.a, { from = e.from, ctx = { players = ctx.players, host = e.host }, check = true })
					expect.truthy(t.ok, "taken: " .. tostring(t.why))
					expect.eq(c.s:hash(), e.h, c.id .. " after action " .. c.at)
				end
				local control = seats.controlFor(ctx, c.id)
				if not seats.sameControl(control, c.control) then
					c.control, c.arms = control, nil
					c.s:setControl { sides = control.sides, cpu = control.cpu, me = c.id }
				end
				local L = seats.playingSide(ctx, c.id)
				expect.eq(c.s.mine, L)
				local rec, arm, out = c.s.race.rec[L], nil, nil
				if not rec.out and now < 40000 and now >= rec.known then
					if not c.arms then
						-- (asked once a throw: `need` is dear, and the race is long)
						local need = c.s:need()
						expect.eq(need.kind, "throw")
						expect.truthy(seats.mayAct(json.decode(json.encode(need)), ctx, c.id))
						c.n = c.n + 1; c.arms, c.k = armsFor(c.s, c.n % 3 == 2), 1
					end
					arm = c.arms[c.k]
					c.k = math.min(c.k + 1, #c.arms)
				end
				if now >= 40000 and not c.s.race.rec[L].out then
					local a = { type = "variant", act = "leave", lane = L, t = now }
					local t = trust.apply(c.s, a, { from = c.id, ctx = ctx, check = true })
					expect.truthy(t.ok, tostring(t.why))
					out = { actions = { a }, hashes = { c.s:hash() } }
				elseif now >= 40000 and control.cpu and c.s:need().variant.computersOnly then
					out = { actions = {}, hashes = {} }
					for i, st in ipairs(c.s:cpuPlay {}.steps) do out.actions[i], out.hashes[i] = st.a, st.h end
				else
					out = c.s:frame { dt = 1 / 60, now = now, arm = arm }
				end
				for i, act in ipairs(out.actions) do
					if act.type == "throw" and act.lane == L then
						c.arms = nil
						threw[L] = (threw[L] or 0) + 1
					elseif act.lane and act.lane ~= L then
						hosts[c.id] = (hosts[c.id] or 0) + 1
					end
					log[#log + 1] = { a = json.decode(json.encode(act)), from = c.id, host = ctx.host, h = out.hashes[i],
						over = i == #out.actions and c.s.phase == "over" or nil, t = now }
				end
				c.at = #log
			end
		end
	end
	expect.truthy(over(), "the race ends")
	local last
	for _, c in ipairs(clients) do
		if c.at == #log then last = last or c.s; expect.eq(c.s:hash(), log[#log].h) end
	end
	return { s = last, log = log, clients = clients, threw = threw, hosts = hosts, ms = now, ctx = ctx }
end

test("three people and five computers, from the lobby to the end: every client one hash, and it verifies", function()
	local doc, setup, start = shared(3)
	expect.eq(doc.match.players.C[1].id, "m3")
	expect.eq(doc.match.players.D[1].name, "Pro Bot")
	-- Kim is away for ten seconds; the host goes at 22 s and Sam's client has the computers, and
	-- keeps them when Alex is back
	local g = play(doc, start, function(id, now)
		return id == "m3" and now > 8000 and now < 18000 or id == "m1" and now > 22000 and now < 30000
	end)
	local s = g.s
	expect.truthy(g.threw.A and g.threw.B and g.threw.C, "all three threw")
	expect.truthy(g.hosts.m1 > 5 and (g.hosts.m2 or 0) > 5, "one host's computers, then the next's")
	local after = 0
	for _, e in ipairs(g.log) do
		if e.from == "m3" and e.a.type == "throw" then
			expect.eq(e.a.lane, "C", "her own lane, before and after")
			if e.t > 18000 then after = after + 1 end
		end
	end
	expect.truthy(after > 0, "she threw again when she was back")
	local log = {}
	for i, e in ipairs(g.log) do log[i] = { a = e.a, h = e.h, from = e.from } end
	-- as a service checks it: from the setup, with the document's players
	local snap = s:snapshot()
	do
		local d = { log = log, snap = snap, verify = true, players = doc.match.players, setup = setup, h0 = doc.match.hash }
		local f = tw.web.badgefacts.ofMode(d)
		expect.truthy(f.ok, tostring(f.why or f.step))
		expect.eq(f.winner, s.race.winner)
		local places = {}
		for _, L in ipairs(EIGHT) do
			places[f.seats[L].place] = true
			expect.eq(f.seats[L].cpu, (L > "C") or nil)
		end
		expect.eq(#places, 8)
		d.log = { table.unpack(log) }
		d.log[3] = { a = log[4].a, h = log[3].h }
		expect.eq(tw.web.badgefacts.ofMode(d).ok, false, "a log that is not the race's")
	end
	-- the lobby after it
	local back = lobby.backToLobby(doc, nil, s.race.winner)
	expect.eq(json.encode(back.teams), '{"A":["m1","m3"],"B":["m2"]}')
	expect.eq(back.variantOptions.level, "pro")
	expect.eq(lobby.lineup(back, MEMBERS).players.H[1].name, "Pro Bot 5")
end)

-- m3 plays no more after her lane's clock; m1 (the host) and m2 leave, and then the computers.
test("a person who has gone: the host's leave puts them out, and they never win for it", function()
	local doc, setup, start = shared(3)
	local ctx = { players = doc.match.players, host = "m1", connected = { "m1", "m2" } }
	local function race() return session.restore(start, nil, { strict = true }) end
	local function both(list, a, from)
		local h
		for _, s in ipairs(list) do
			local t = trust.apply(s, a, { from = from, ctx = ctx, check = true })
			expect.truthy(t.ok, tostring(t.why))
			h = h or s:hash()
			expect.eq(s:hash(), h, "every client the same")
		end
		return { a = a, from = from, h = h }
	end
	local function leave(L, t) return { type = "variant", act = "leave", lane = L, t = t } end
	-- in the middle of a race
	local two = { race(), race() }
	local e = both(two, leave("C", 30000), "m1")
	expect.eq(two[1].race.rec.C.out, "left"); expect.eq(two[1].race.phase, "race")
	expect.eq(trust.apply(two[1], leave("B", 30000), { from = "m3", ctx = ctx, check = true }).ok, false)
	expect.eq(session.restore(two[1]:snapshot()):hash(), e.h)
	-- everybody else out: with computers it takes minutes, so eight people here
	local PEOPLE = { "Player 1", "Player 2", "Player 3", "Player 4", "Player 5", "Player 6", "Mighty Maple", "Alex" }
	local o = json.decode(json.encode(setup))
	for i, p in ipairs(o.variantOptions.players) do p.name, p.key, p.cpu = PEOPLE[i], "m" .. i, nil end
	o.teams = nil
	local s0 = session.newFromSetup(o)
	local begin, players = s0:snapshot(), {}
	for i, L in ipairs(EIGHT) do players[L] = { { id = "m" .. i, name = PEOPLE[i] } } end
	ctx.players = players
	local cs = { session.restore(begin), session.restore(begin), session.restore(begin) }
	local log = {}
	for i, L in ipairs(EIGHT) do
		if L ~= "C" then log[#log + 1] = both(cs, leave(L, 40000 + i), "m" .. i) end
	end
	expect.eq(cs[1].race.phase, "photo"); expect.eq(cs[1].race.leader, "C")
	-- at the time it is now she would be the last lane in, and the winner: not to be had
	expect.eq(trust.apply(cs[1], leave("C", 41000), { from = "m1", ctx = ctx, check = true }).ok, false)
	local at = math.max(0, cs[1]:need().variant.lanes.C.clock)
	log[#log + 1] = both(cs, leave("C", at), "m1")
	local r = cs[1].race
	expect.eq(r.phase, "over"); expect.eq(r.rec.C.out, "left")
	expect.eq(r.winner, "H", "the last to go"); expect.eq(r.order[8], "C")
	expect.eq(cs[1]:facts("C").result, "lost")
	local f = tw.web.badgefacts.ofMode { start = begin, log = log, snap = cs[1]:snapshot(), verify = true, players = players }
	expect.truthy(f.ok, tostring(f.why or f.step)); expect.eq(f.winner, "H")
	local again, info = trust.rebuild { start = begin, log = log, ctx = { host = "m1", players = players } }
	expect.truthy(info.ok and info.over, tostring(info.why)); expect.eq(again:hash(), log[#log].h)
	-- the replay's own document is the pitch's
	local rep = tw.web.replay.new { start = begin, log = log, names = "check", document = true }
	expect.truthy(not rep:finish().differs)
	local over, why = rep:document()
	expect.truthy(over, tostring(why))
	expect.eq(json.encode(over.teams), '{"A":["m1","m3","m5","m7"],"B":["m2","m4","m6","m8"]}')
	expect.eq(over.match.players.C[1].id, "m3"); expect.eq(#over.match.players.H, 1)
	log[#log].from = "m2"
	expect.eq(select(2, trust.rebuild { start = begin, log = log, ctx = { host = "m1", players = players } }).ok, false)
end)

test("a replay's document is the shared pitch's, with its computers", function()
	local doc, setup = shared(5)
	-- (a short log: the computers only let the time run out, which no live check would take)
	local s, log = session.newFromSetup(json.decode(json.encode(setup))), {}
	for i, L in ipairs(EIGHT) do
		local a = { type = "variant", act = i <= 3 and "leave" or "mark", lane = L, t = i <= 3 and 5000 + i or 600000 }
		expect.truthy(s:apply(a).ok)
		log[i] = { a = a, h = s:hash() }
	end
	expect.eq(s.phase, "over")
	local rep = tw.web.replay.new { setup = setup, h0 = doc.match.hash, log = log, names = "check", document = true }
	expect.truthy(not rep:finish().differs)
	local d, why = rep:document()
	expect.truthy(d, tostring(why))
	expect.eq(json.encode(d.match.players), json.encode(doc.match.players))
	expect.eq(d.variantOptions.level, "pro")
	expect.eq(json.encode(d.match.setup), json.encode(setup))
	-- with other member ids than the racers' keys
	rep = tw.web.replay.new { setup = setup, h0 = doc.match.hash, log = log, names = "check",
		document = { ids = { A = { "other" }, C = { "third" } }, host = "other" } }
	rep:finish()
	local e, no = rep:document()
	expect.truthy(e, tostring(no))
	expect.eq(json.encode(e.teams), '{"A":["other","third"],"B":["m2"]}')
	expect.eq(e.match.players.A[1].id, "other"); expect.eq(e.match.host, "other")
	expect.eq(json.encode(e.match.setup), json.encode(setup))
	expect.truthy(tw.web.namecheck.document(json.decode(json.encode(d)), MEMBERS).allowed)
end)

test("nobody sends another lane's action, and only the host a computer's", function()
	local doc, _, start = shared(5)
	local s = session.restore(start, nil, { strict = true })
	s:setControl { lanes = lobby.LANES, cpu = true }
	local ctx = { players = doc.match.players, host = "m1" }
	local bot = s:cpuNext("H")
	expect.eq(trust.sender(s, bot, "m3", ctx), "the computer's lane is the host's")
	expect.eq(trust.sender(s, bot, "m1", ctx), nil)
	local leave = { type = "variant", act = "leave", lane = "C", t = 1000 }
	expect.eq(trust.sender(s, leave, "m3", ctx), nil)
	expect.eq(trust.sender(s, leave, "m1", ctx), nil, "the host says she has gone")
	expect.truthy(trust.sender(s, leave, "m2", ctx), "and nobody else does")
	for _, a in ipairs { { type = "resign", side = "C" }, { type = "variant", act = "mark", lane = "C", t = 1000 },
		{ type = "throw", lane = "C", t = 1000, seq = 0 } } do
		expect.truthy(trust.sender(s, a, "m1", ctx), "nothing else of hers is the host's: " .. a.type)
	end
	-- King Race on a pitch is the same (4.3.0)
	local kr = lobby.joinTeam(lobby.joinTeam(lobby.setPitch(nil, { variant = "speed" }), "m1", "A"), "m2", "B")
	local lu = lobby.lineup(kr, MEMBERS)
	local king = session.newFromSetup(json.decode(json.encode(lobby.matchOptions(kr, lu, 5, START))))
	expect.eq(trust.sender(king, { type = "variant", act = "leave", lane = "B", t = 1000 }, "m1", { players = lu.players, host = "m1" }), nil)
	for _, a in ipairs { { type = "variant", act = "leave", lane = "I", t = 1000 }, { type = "resign", side = "I" },
		{ type = "throw", lane = "I", t = 1000, seq = 0 }, { type = "variant", act = "leave", lane = 3, t = 1000 },
		{ type = "variant", act = "leave", lane = "H", t = 1000 } } do
		local before = s:hash()
		expect.eq(trust.apply(s, a, { from = "m1", ctx = ctx, check = true }).ok, false)
		expect.eq(s:hash(), before)
	end
	-- people whose lanes carry no key are known by the match's players, in every lane
	local o = json.decode(start).opts
	for _, p in ipairs(o.variantOptions.players) do p.key = nil end
	local n = session.newFromSetup(o)
	expect.eq(trust.sender(n, leave, "m3", ctx), nil)
	expect.truthy(trust.sender(n, leave, "m2", ctx))
end)

test("a start is renamed by lane, the first two with their sides", function()
	local _, _, start = shared(5)
	local renamed = session.renameStart(start, { A = "Mighty Maple", B = "Ann", C = "Kim" })
	expect.truthy(session.startCheck(renamed))
	local n = tw.web.namecheck.snapshot(renamed)
	expect.truthy(n.allowed, json.encode(n.refused))
	local s = session.restore(renamed, nil, { names = "check" })
	expect.eq(s.seats[1].name .. ", " .. s.seats[2].name .. ", " .. s.seats[3].name, "Mighty Maple, Ann, Kim")
	expect.eq(renamed:find("Alex", 1, true), nil); expect.eq(renamed:find("Sam", 1, true), nil)
	expect.eq(pcall(session.renameStart, start, { I = "Ann" }), false)
end)
