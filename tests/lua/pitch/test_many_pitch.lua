-- (4.1.4) A pitch of Kubb 99: a lobby of up to six a side, a match of eight to twelve lanes (pitch/lobby
-- "a game of lanes", core/modes `pitch`). Played whole: tests/lua/session/test_mode_speed_many_shared.lua.
import "session/api"
import "pitch/api"
tw.web.session.useTune("pointer")
local json, lobby, seats, E = tw.web.json, tw.shared.lobby, tw.shared.seats, tw.shared.engines
local START = { year = 2026, month = 12, day = 25, hour = 12, min = 0 }
local LANES = { "A", "B", "C", "D", "E", "F", "G", "H" }
local PITCH = "variant:speed:" .. tw.modes.get("speed").rev .. ":many:pitch:12"
local NAMES = { "Alex", "Sam", "Kim", "Lou", "Max", "Pat", "Ida", "Bo", "Ann", "Joe", "Liv", "Tom", "Eva" }

local function wire(v) return json.decode(json.encode(v), true) end
local function call(name, a)
	local out = json.decode(kubbCall("pitch." .. name, json.encode(a)), true)
	if out.error then error(out.error, 0) end
	if rawequal(out.value, json.null) then return nil end
	return out.value
end
local function member(i, change)
	local me = { name = NAMES[i], engine = tw.engine.version .. "+engines", engines = { lobby.ENGINE }, features = lobby.features() }
	for k, v in pairs(change or {}) do me[k] = v end
	return { id = "m" .. i, connected = true, me = me }
end
local function members(n) local out = {} for i = 1, n do out[i] = member(i) end return out end
local function empty()
	return lobby.setOptions(lobby.setPitch(nil, { variant = "speed" }), { game = "many" })
end
-- as clients join: the side with fewer people, A when level
local function pitch(n)
	local d = empty()
	for i = 1, n do d = call("joinTeam", { doc = d, id = "m" .. i, side = #d.teams.B < #d.teams.A and "B" or "A" }) end
	return d
end

test("one to eight people take lanes in the order they came, computers the rest", function()
	for n = 1, 8 do
		local d, ms = pitch(n), members(n)
		local lu = call("lineup", { doc = d, members = ms })
		expect.truthy(rawequal(lu.cpu, json.null))
		for i, L in ipairs(LANES) do
			expect.eq(#lu.players[L], 1)
			local p = lu.players[L][1]
			if i <= n then
				expect.eq(p.id, "m" .. i); expect.eq(p.name, NAMES[i]); expect.eq(p.cpu, nil)
			else
				expect.eq(p.id, "cpu:" .. i - n); expect.eq(p.name, tw.botnames.name("beginner", i - n))
				expect.eq(p.level, "beginner"); expect.eq(p.cpu, true)
			end
		end
		expect.eq(call("startCheck", { players = lu.players, members = ms, host = "m1", doc = d }).ok, true, n .. " may start")
		local setup = call("matchOptions", { doc = d, lineup = lu, seed = 7, start = START })
		expect.eq(#setup.variantOptions.players, 8)
		expect.eq(setup.variantOptions.players[1].key, "m1")
		expect.eq(setup.variantRules, 5)
		local s = tw.web.session.newFromSetup(json.decode(json.encode(setup)))
		local doc = call("startMatch", { doc = d, snap = s:snapshot(), hash = s:hash(), players = lu.players,
			cpu = lu.cpu, host = "m1", setup = setup, members = ms })
		expect.eq(#doc.match.players.H, 1)
		expect.eq(s:laneCpu("H"), n < 8)
		expect.eq(call("engineFor", { doc = d, members = ms, host = "m1" }).engine, lobby.ENGINE)
	end
	for n = 9, 12 do
		local d, ms = pitch(n), members(n)
		local lu = call("lineup", { doc = d, members = ms })
		for i, L in ipairs(lobby.LANES) do expect.eq(i <= n, lu.players[L] ~= nil and lu.players[L][1].id == "m" .. i, n .. " " .. L) end
		expect.eq(call("startCheck", { players = lu.players, members = ms, host = "m1", doc = d }).ok, true, n .. " may start")
		local setup = call("matchOptions", { doc = d, lineup = lu, seed = 7, start = START })
		local s = tw.web.session.newFromSetup(json.decode(json.encode(setup)))
		expect.eq(#s.race.lanes, n)
		expect.truthy(call("startMatch", { doc = d, snap = s:snapshot(), hash = s:hash(), players = lu.players,
			cpu = lu.cpu, host = "m1", setup = setup, members = ms }))
	end
	local d = pitch(12)
	for _, side in ipairs { "A", "B" } do expect.eq(lobby.joinTeam(d, "m13", side), nil, "no thirteenth") end
	expect.eq(lobby.lineup(empty(), members(2)), nil, "nobody plays")
	expect.eq(lobby.lineup(pitch(2), {}), nil, "nobody is there")
end)

test("a place left empty leaves no gap, and sides may be uneven", function()
	local d = pitch(6)
	d = lobby.joinTeam(d, "m3", json.null) -- A: m1 m5, B: m2 m4 m6
	local lu = lobby.lineup(d, members(6))
	local ids = {}
	for i, L in ipairs(LANES) do ids[i] = lu.players[L][1].id end
	expect.eq(table.concat(ids, " "), "m1 m2 m5 m4 m6 cpu:1 cpu:2 cpu:3")
	d.teams = { A = {}, B = { "m2" } }
	expect.eq(lobby.lineup(d, members(6)).players.A[1].id, "m2", "lane A is always a person's")
	local ms = members(8)
	for _, m in ipairs(ms) do m.me.name = "" end
	lu = lobby.lineup(pitch(8), ms)
	for _, L in ipairs(LANES) do expect.truthy(tw.web.namecheck.isDefault(lu.players[L][1].name), lu.players[L][1].name) end
end)

test("the computers' level is the pitch's, and no match has it", function()
	local d = pitch(2)
	expect.eq(call("setOptions", { doc = d, options = { variantOptions = { level = "beginner" } } }), nil, "the default")
	for _, bad in ipairs { { level = "kid" }, { level = 3 }, { level = "pro", rules = 3 }, { players = {} } } do
		expect.eq(call("setOptions", { doc = d, options = { variantOptions = bad } }), nil)
	end
	local pro = call("setOptions", { doc = d, options = { variantOptions = { level = "pro" } } })
	expect.eq(json.encode(pro.variantOptions), '{"level":"pro"}')
	expect.eq(call("setOptions", { doc = pro, options = { variantOptions = json.object {} } }).variantOptions, nil)
	local lu = lobby.lineup(pro, members(2))
	expect.eq(lu.players.C[1].name, "Pro Bot"); expect.eq(lu.players.H[1].name, "Pro Bot 6")
	local setup = lobby.matchOptions(pro, lu, 7, START)
	expect.eq(setup.variantOptions.level, nil)
	expect.eq(setup.variantOptions.players[8].level, "pro")
	-- a race given it at Home is the race it was
	local function home(level)
		local o = wire(setup)
		o.variantOptions.level = level
		return tw.web.session.newFromSetup(json.decode(json.encode(o))):hash()
	end
	expect.eq(home("club"), home(nil))
	-- how a client finds it: not one of the game's options, so no card at Home grows a row
	for _, m in ipairs(tw.modes.offered()) do
		if m.id == "speed" then
			expect.eq(m.seats, 6); expect.eq(m.games[1].pitch.fill, 2); expect.eq(m.games[1].pitch.lanes, 12); expect.eq(m.games[1].seats, 6)
			local g = m.games[2]
			expect.eq(g.options, nil)
			expect.eq(g.seats, 6); expect.eq(g.pitch.seats, 6); expect.eq(g.pitch.lanes, 12); expect.eq(g.pitch.fill, 8)
			expect.eq(g.pitch.options[1].id, "level"); expect.eq(#g.pitch.options[1].choices, 3)
		end
	end
	expect.eq(lobby.addComputer(d, "B", "club"), nil, "computers come by themselves")
	-- King Race with the same three: a lane each, and no computer unless one person is alone
	local kr = lobby.setOptions(pitch(3), { game = "kingrace" })
	local three = lobby.lineup(kr, members(3))
	expect.eq(three.players.C[1].id, "m3"); expect.eq(three.players.D, nil)
	expect.eq(#tw.web.session.newFromSetup(wire(lobby.matchOptions(kr, three, 7, START))).race.lanes, 3)
	local one = lobby.lineup(lobby.setOptions(pitch(1), { game = "kingrace" }), members(1))
	expect.eq(one.players.B[1].name, "Beginner Bot"); expect.eq(one.players.C, nil)
end)

test("START needs the pitch feature of everyone but the host, each game its own", function()
	local d, ms = pitch(3), members(3)
	local lu = lobby.lineup(d, ms)
	local old = {}
	for _, f in ipairs(lobby.features()) do if f ~= PITCH then old[#old + 1] = f end end
	expect.eq(#old, #lobby.features() - 1)
	ms[3] = member(3, { features = old })
	local r = call("startCheck", { players = lu.players, members = ms, host = "m1", doc = d })
	expect.eq(r.ok, false); expect.eq(r.why, "variant"); expect.eq(table.concat(r.differ, " "), "m3")
	expect.truthy(r.text:find("update it", 1, true))
	expect.eq(call("startCheck", { players = lu.players, members = ms, host = "m3", doc = d }).ok, true, "the host runs this engine")
	local kr = lobby.joinTeam(lobby.joinTeam(lobby.setPitch(nil, { variant = "speed" }), "m1", "A"), "m3", "B")
	expect.eq(lobby.startCheck(lobby.lineup(kr, ms).players, ms, "m1", false, kr).ok, true)
	expect.eq(#lobby.lineup(kr, ms).players.B, 1); expect.eq(lobby.lineup(kr, ms).players.C, nil)
	-- (the pitch server asks the host's features for each option the document has)
	local has = {}
	for _, f in ipairs(E.announce({ lobby.ENGINE }, lobby.ENGINE).features) do has[f] = true end
	expect.eq(has[PITCH], true); expect.eq(has["variant:speed:2:level"], true)
end)

test("hostile: a lineup that is not one player in each of eight lanes never starts", function()
	local d, ms = pitch(3), members(3)
	local good = lobby.lineup(d, ms)
	local setup = wire(lobby.matchOptions(d, good, 7, START))
	local function start(players, s)
		return call("startMatch", { doc = d, snap = "x", hash = "h", players = players, host = "m1", setup = s or setup, members = ms })
	end
	expect.truthy(start(good.players))
	local bad = {
		["a gap"] = function(p) p.J = { { id = "m9", name = "Ann" } } end,
		["a thirteenth"] = function(p) p.M = { { id = "m9", name = "Ann" } } end,
		["a lane missing"] = function(p) p.D = nil end,
		["an empty lane"] = function(p) p.D = {} end,
		["two in a lane"] = function(p) p.B[2] = { id = "m9", name = "Ann" } end,
		["one person twice"] = function(p) p.B = p.A end,
		["a person as a computer"] = function(p) p.B[1].cpu = true end,
		["a computer as a person"] = function(p) p.H[1].cpu = nil end,
		["a level it has not"] = function(p) p.H[1].level = "kid" end,
		["no name"] = function(p) p.B[1].name = 7 end,
		["not a list"] = function(p) p.C = "m3" end,
		["only computers"] = function(p) for i, L in ipairs { "A", "B", "C" } do p[L] = { { id = "cpu:" .. 5 + i, name = "Club Bot", level = "club", cpu = true } } end end,
	}
	for what, change in pairs(bad) do
		local p = wire(good.players)
		change(p)
		local r = call("startCheck", { players = p, members = ms, host = "m1", doc = d })
		expect.eq(r.ok, false, what); expect.truthy(type(r.text) == "string", what)
		expect.eq(start(p), nil, what)
		expect.eq(pcall(lobby.matchOptions, d, { players = p }, 7, START), false, what)
	end
	for what, change in pairs {
		["another racer"] = function(l) l[2].name = "Ann" end, ["fewer racers"] = function(l) l[8] = nil end,
		["another key"] = function(l) l[2].key = "m9" end,
	} do
		local s = wire(setup)
		change(s.variantOptions.players)
		expect.eq(start(good.players, s), nil, what)
	end
	-- a document of any shape is read, and seats no more than six a side, once each
	local all = members(13)
	for _, teams in ipairs {
		{ A = { "m1", "m2", "m3", "m4", "m5", "m6" }, B = { "m1", "m1", "m7", "m8", "m9" }, C = { "m9" } },
		{ A = { "cpu:1", "m1", 7, { } }, B = "m2" },
	} do
		local x = empty()
		x.teams, x.computers = teams, { ["cpu:1"] = { level = "club" } }
		x = wire(x)
		expect.eq(call("lobbyOf", { doc = x }).computers, nil)
		local lu, seen = call("lineup", { doc = x, members = all }), {}
		for _, L in ipairs(LANES) do
			expect.eq(seen[lu.players[L][1].id], nil); seen[lu.players[L][1].id] = true
		end
		expect.eq(lu.players.M, nil)
		expect.eq(call("startCheck", { players = lu.players, members = all, host = "m1", doc = x }).ok, true)
	end
	local x = wire(d)
	x.variantOptions = { level = "expert" }
	expect.eq(lobby.lineup(x, ms).players.H[1].level, "beginner")
	expect.eq(lobby.startCheck(good.players, ms, "m1", false, x).why, "variant", "an option of another version")
end)

test("who acts is by lane: each for their own, the host for the computers too, nobody for one away", function()
	local d, ms = pitch(3), members(3)
	local ctx = { players = lobby.lineup(d, ms).players, cpu = json.null, host = "m1", connected = { "m1", "m2", "m3" } }
	local function control(me) return json.encode(call("controlFor", { ctx = ctx, me = me })) end
	expect.eq(control("m1"), '{"cpu":true,"sides":["A"]}')
	expect.eq(control("m3"), '{"cpu":false,"sides":["C"]}')
	expect.eq(control("w1"), '{"cpu":false,"sides":[]}')
	expect.eq(call("playingSide", { ctx = ctx, me = "m3" }), "C")
	expect.eq(call("playingSide", { ctx = ctx, me = "cpu:1" }), nil)
	local need = { kind = "throw", side = "A", lane = "C", setup = { thrower = { key = "m3" } } }
	expect.eq(call("mayAct", { need = need, ctx = ctx, me = "m3" }), true)
	expect.eq(call("mayAct", { need = need, ctx = ctx, me = "m1" }), false)
	expect.eq(call("shownActor", { need = need, ctx = ctx }), "m3")
	expect.eq(call("shownActor", { need = { kind = "throw", side = "A", lane = "H", cpu = true }, ctx = ctx }), "cpu")
	ctx.connected = { "m1", "m2" }
	expect.eq(#call("actorsFor", { need = need, ctx = ctx }), 0)
	-- a watcher who is the host throws for the computers and for nobody else
	ctx.host = "w1"
	expect.eq(control("w1"), '{"cpu":true,"sides":[]}')
	-- a game of two sides is as it was
	ctx.players = { A = ctx.players.A, B = ctx.players.B }
	expect.eq(control("w1"), '{"cpu":true,"sides":["A","B"]}')
	expect.eq(call("actorsFor", { need = need, ctx = ctx })[1], "w1")
end)

test("names: a document's players are read in every lane, and a key that is none is refused", function()
	local d, ms = pitch(3), members(3)
	local lu = lobby.lineup(d, ms)
	local setup = wire(lobby.matchOptions(d, lu, 7, START))
	local s = tw.web.session.newFromSetup(json.decode(json.encode(setup)))
	local doc = lobby.startMatch(d, { snap = s:snapshot(), hash = s:hash(), players = lu.players, cpu = lu.cpu, host = "m1",
		setup = setup, members = ms })
	local function check(change)
		local x = json.decode(json.encode(doc))
		if change then change(x.match) end
		return tw.web.namecheck.document(x, ms)
	end
	local fine = check()
	expect.truthy(fine.allowed, json.encode(fine.refused))
	for what, change in pairs {
		["a lane's player"] = function(m) m.players.H[1].name = "<b>hi</b>" end,
		["a person as a bot"] = function(m) m.players.C[1].name = "Club Bot" end,
		["a thirteenth player"] = function(m) m.players.M = m.players.H end,
		["a racer of the setup"] = function(m) m.setup.variantOptions.players[3].name = "<b>hi</b>" end,
		["a racer named as a bot"] = function(m) m.setup.variantOptions.players[3].name = "Club Bot" end,
		["a racer's key"] = function(m) m.setup.variantOptions.players[3].key = string.rep("x", 65) end,
		["a lane the race does not list"] = function(m)
			local r = json.decode(m.snap)
			r.lanes.I = r.lanes.H
			m.snap = json.encode(r)
		end,
		["a ninth lane"] = function(m)
			local r = json.decode(m.snap)
			r.lanes.I, r.race.lanes[9] = r.lanes.H, "I"
			m.snap = json.encode(r)
		end,
	} do
		expect.eq(check(change).allowed, false, what)
	end
end)
