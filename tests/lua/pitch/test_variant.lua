-- A game mode's pitch (4.0.0; pitch/lobby "a game mode's pitch"), with the tests' own mode:
-- the document's `variant`, one a side, its own scenes and who may start. Whole matches of
-- every mode on a shared pitch are tests/lua/session/test_mode_shared.lua's.
import "session/api"
import "pitch/api"
import "tests/lua/session/testmode"
import "tests/lua/session/testgames"
tw.web.session.useTune("pointer")
local json, lobby = tw.web.json, tw.shared.lobby
local START = { year = 2026, month = 12, day = 21, hour = 12, min = 0 }

local function me(name, features)
	return { name = name, engine = tw.engine.version, features = features or lobby.features() }
end
local MEMBERS = { { id = "m1", me = me("Alex") }, { id = "m2", me = me("Sam") } }

local function pitchDoc(scene)
	local d = lobby.setPitch(nil, { variant = "tally", scene = scene, open = true })
	d = lobby.joinTeam(d, "m1", "A")
	return lobby.joinTeam(d, "m2", "B")
end

test("setPitch writes the first mode, and the mode says what the pitch holds", function()
	local d = pitchDoc()
	expect.eq(d.variant, "tally")
	expect.eq(d.open, true, "any pitch may be open (4.3.0)")
	expect.eq(lobby.openListing(d, MEMBERS).seats, 2)
	expect.eq(lobby.openListing(lobby.setAccess(d, false), MEMBERS), nil)
	expect.eq(lobby.setPitch(d, { variant = "other" }), nil, "setGame changes it")
	expect.eq(lobby.setPitch(d, { scene = "beach" }), nil, "no scene of Kubb's")
	expect.eq(lobby.setPitch(d, { scene = "ledger" }).settings.scene, "ledger")
	expect.eq(lobby.pitchOf(d).scene, "abacus")
	expect.eq(lobby.pitchOf(d).variant, "tally")
	local o = lobby.optionsOf(d) -- none named: the scene the match will play
	local mo = lobby.matchOptions(d, lobby.lineup(d, MEMBERS), 1, START)
	expect.eq(o.scene, "abacus")
	expect.eq(o.scene .. o.surface .. o.set, mo.scene .. mo.surface .. mo.set)
	expect.eq(lobby.joinTeam(d, "m3", "A"), nil, "one a side")
	expect.eq(lobby.addComputer(d, "B", "club"), nil)
	expect.eq(lobby.setOptions(d, { stacking = "on", wind = "strong" }), nil)
	expect.eq(lobby.setOptions(d, { variantOptions = { target = 0 } }), nil, "its options are checked")
	expect.eq(lobby.setOptions(d, { variantOptions = { target = 9 } }).variantOptions.target, 9)
	expect.eq(#lobby.optionRows("abacus").rows, 3)
	expect.eq(#lobby.optionRows("ledger").rows, 1)
	expect.eq(json.decode(json.encode(lobby.lobbyOf(json.decode(json.encode(d))))).variant, "tally")
	expect.eq(lobby.setPitch(nil, { variant = "nosuch" }) and lobby.setPitch(nil, { variant = "nosuch" }).variant, nil)
end)

test("a Kubb pitch names no mode and takes no mode's scene", function()
	local d = lobby.setPitch(nil, { scene = "beach", open = true })
	expect.eq(d.variant, nil)
	expect.eq(d.open, true)
	expect.eq(lobby.pitchOf(d).variant, nil)
	expect.eq(lobby.setPitch(d, { scene = "ledger" }), nil)
	expect.truthy(not json.encode(d):find("variant", 1, true))
end)

test("a client without the mode, or with another revision, stops START with words", function()
	local d = pitchDoc()
	local lu = lobby.lineup(d, MEMBERS)
	expect.eq(lobby.startCheck(lu.players, MEMBERS, "m1", false, d).ok, true)
	for _, f in ipairs { {}, { "variant:tally:2" } } do
		local r = lobby.startCheck(lu.players, { MEMBERS[1], { id = "m2", me = me("Sam", f) } }, "m1", false, d)
		expect.eq(r.ok, false)
		expect.eq(r.why, "variant")
		expect.eq(r.differ[1], "m2")
	end
	-- a host of several engines passes its members through speakAs first
	local E = tw.shared.engines
	local function through(engine)
		local a = E.announce({ "3.3.2", tw.engine.version }, engine)
		a.name = "Sam"
		return lobby.startCheck(lu.players, E.speakAs({ MEMBERS[1], { id = "m2", me = a } }, lobby.ENGINE), "m1", false, d)
	end
	expect.eq(through(tw.engine.version).ok, true)
	expect.eq(through("3.3").why, "variant", "not announced for this engine yet")
	d.variant = "nosuch"
	expect.eq(lobby.startCheck(lu.players, MEMBERS, "m1", false, d).why, "variant")
	local match = { engine = lobby.ENGINE, setup = { variant = "tally", variantRev = 2 } }
	expect.eq(lobby.mayPlay(tw.engine.version, match).why, "variant")
	match.setup.variantRev = 3
	expect.eq(lobby.mayPlay(tw.engine.version, match).ok, true)
end)

test("a pitch of a mode with several games: the host picks which", function()
	local d = lobby.joinTeam(lobby.setPitch(nil, { variant = "duo" }), "m1", "A")
	expect.eq(d.game, nil)
	expect.eq(lobby.optionsOf(d).game, "first")
	expect.eq(lobby.optionRows("bench").rows[1][1], "game")
	expect.eq(lobby.setOptions(d, { game = "first" }), nil)
	expect.eq(lobby.setOptions(d, { game = "other" }), nil)
	local e = lobby.setOptions(d, { game = "few", variantOptions = { goal = 5 } })
	expect.eq(e.game, "few")
	expect.eq(e.variantOptions.goal, 5)
	expect.eq(lobby.setOptions(e, { game = "first" }).variantOptions, nil, "another game's options do not carry over")
	local setup = lobby.matchOptions(e, lobby.lineup(e, MEMBERS), 1, START)
	expect.eq(setup.game, "few")
	expect.eq(lobby.lobbyOf({ game = "few" }).game, nil, "Kubb has no games")
end)

-- (4.0.15) A game with a rules number of its own: two engines of one `rev` may hold different ones.
test("a game's own rules number is announced, needed at START and held by mayPlay", function()
	local def = tw.modes.get("speed", "many")
	local rules = "variant:speed:" .. def.rev .. ":many:rules:"
	local function has(list, f) for _, x in ipairs(list) do if x == f then return true end end return false end
	expect.truthy(has(lobby.features(), rules .. def.rules))
	local d = lobby.setPitch(nil, { variant = "speed" })
	d = lobby.joinTeam(lobby.joinTeam(d, "m1", "A"), "m2", "B")
	local kr, d2 = d, lobby.setOptions(d, { game = "many" })
	expect.eq(d2.game, "many")
	local function start(doc, own)
		local f = { "botNames", "variant:speed:" .. def.rev, "variant:speed:" .. def.rev .. ":kingrace:pitch:12" }
		if own then f[4], f[5] = rules .. own, "variant:speed:" .. def.rev .. ":many:pitch:12" end
		return lobby.startCheck(lobby.lineup(doc, MEMBERS).players, { MEMBERS[1], { id = "m2", me = me("Sam", f) } }, "m1", false, doc)
	end
	expect.eq(start(d2, def.rules).ok, true)
	for _, own in ipairs { false, def.rules - 1, def.rules + 1 } do
		local r = start(d2, own)
		expect.eq(r.ok, false)
		expect.eq(r.why, "variant")
		expect.eq(r.differ[1], "m2")
	end
	expect.eq(start(kr).ok, true, "King Race has none")

	local setup = json.decode(json.encode(lobby.matchOptions(d2, lobby.lineup(d2, MEMBERS), 1, START)))
	expect.eq(setup.variantRules, def.rules)
	expect.eq(lobby.matchOptions(kr, lobby.lineup(kr, MEMBERS), 1, START).variantRules, nil)
	local match = { engine = lobby.ENGINE, setup = setup }
	expect.eq(lobby.mayPlay(tw.engine.version, match).ok, true)
	for _, n in ipairs { false, def.rules - 1, def.rules + 1 } do
		setup.variantRules = n or nil
		local r = lobby.mayPlay(tw.engine.version, match)
		expect.eq(r.ok, false)
		expect.eq(r.why, "variant")
		expect.truthy(r.text:find("another version", 1, true))
	end
	setup.variantRules, setup.variantOptions = nil, { rules = def.rules }
	expect.eq(lobby.mayPlay(tw.engine.version, match).ok, true, "as a race keeps it")
end)

test("Power Kubb's pitch seats up to six a side, people and bots (4.3.0)", function()
	local d = lobby.setPitch(nil, { variant = "power", open = true })
	local members = {}
	for i = 1, 6 do
		for _, side in ipairs { "A", "B" } do
			local id = side .. i
			members[#members + 1] = { id = id, me = me("Player " .. id) }
			if side == "A" or i < 6 then d = lobby.joinTeam(d, id, side) end
		end
	end
	expect.eq(lobby.joinTeam(d, "x", "A"), nil, "full")
	d = lobby.addComputer(d, "B", "club")
	expect.truthy(d, "a bot in the last seat")
	expect.eq(#lobby.lobbyOf(d).teams.A, 6)
	expect.eq(#lobby.lobbyOf(d).teams.B, 6)
	local s = tw.web.session.newFromSetup(json.decode(json.encode(lobby.matchOptions(d, lobby.lineup(d, members), 1, START))))
	expect.eq(#s.opts.teams.B.players, 6)
	expect.eq(s.opts.teams.B.players[6].cpu, true)
end)

-- (4.3.0) A pitch is where people play; any mode may be played on it.
test("the host changes what is played between matches, and everyone stays", function()
	local wire = function(d) return json.decode(json.encode(d)) end
	local NAME = lobby.pitchOf(lobby.setPitch(nil, { name = tw.pitchnames.house.club })).name
	local d = lobby.setPitch(nil, { scene = "beach", open = true, name = NAME })
	for i = 1, 12 do d = lobby.joinTeam(d, "m" .. i, i % 2 == 1 and "A" or "B") end
	d = lobby.setOptions(d, { stacking = "on", raising = "hand", games = "3", computer = "pro" })
	local members = {}
	for i = 1, 12 do members[i] = { id = "m" .. i, me = me("Player" .. i) } end
	local function plays(doc, id, game, lanes)
		doc = wire(doc)
		expect.eq(doc.variant, id); expect.eq(doc.open, true); expect.eq(doc.pitchName, NAME)
		expect.eq(#doc.teams.A, 6); expect.eq(#doc.teams.B, 6)
		local lu = lobby.lineup(doc, members)
		expect.eq(lobby.startCheck(lu.players, members, "m1", false, doc).ok, true)
		local setup = lobby.matchOptions(doc, lu, 5, START)
		local s = tw.web.session.newFromSetup(wire(setup))
		expect.eq(setup.variant, id); expect.eq(setup.game, game)
		if lanes then expect.eq(#s.race.lanes, lanes) end
		if id then expect.eq(setup.raising, lobby.OPTION_DEFAULTS.raising, "Kubb's options are Kubb's") end
		return doc
	end
	d = plays(d, nil, nil)
	for _, x in ipairs { { "speed", "many", 12 }, { "speed", "kingrace", 12 }, { "baseball" }, { "power" } } do
		local to = lobby.setGame(d, { variant = x[1], game = x[2] })
		expect.truthy(to, x[1])
		expect.eq(to.series, nil); expect.eq(to.variantOptions, nil)
		d = plays(to, x[1], x[2], x[3])
		expect.eq(lobby.setGame(d, { variant = x[1], game = x[2] }), nil, "nothing to change")
	end
	d = plays(lobby.setGame(d, { variant = "kubb", scene = "snow" }), nil, nil)
	expect.eq(d.settings.scene, "snow"); expect.eq(d.settings.computer, "pro")
	expect.eq(d.stacking, "on"); expect.eq(d.options.raising, "hand")
	-- a scene alone, one of the mode's own
	expect.eq(lobby.setGame(d, { scene = "speedway" }), nil)
	expect.eq(lobby.setGame(d, { scene = "beach" }).settings.scene, "beach")
	expect.eq(lobby.setGame(d, { variant = "speed", scene = "beach" }), nil)
	-- and what there is no such thing as
	for _, bad in ipairs { { variant = "nosuch" }, { variant = "speed", game = "nosuch" }, { game = "many" }, { variant = 3 }, {} } do
		expect.eq(lobby.setGame(d, bad), nil)
	end
	expect.eq(lobby.setGame(d, nil), nil)
	-- not while a match runs
	local going = wire(d); going.started = true
	expect.eq(lobby.setGame(going, { variant = "speed" }), nil)
end)

test("a race's lobby has no bots' seats, and a mode for fewer refuses a full pitch", function()
	local d = lobby.joinTeam(lobby.setPitch(nil, {}), "m1", "A")
	d = lobby.addComputer(d, "B", "club")
	expect.eq(#lobby.setGame(d, { variant = "power" }).teams.B, 1)
	local r = lobby.setGame(d, { variant = "speed" })
	expect.eq(#r.teams.B, 0); expect.eq(r.computers, nil); expect.eq(r.teams.A[1], "m1")
	expect.eq(lobby.setGame(lobby.joinTeam(d, "m2", "A"), { variant = "tally" }), nil)
end)
