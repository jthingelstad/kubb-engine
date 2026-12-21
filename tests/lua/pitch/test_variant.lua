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

test("the mode is written once, and holds the pitch to itself", function()
	local d = pitchDoc()
	expect.eq(d.variant, "tally")
	expect.eq(d.open, false, "invite only")
	expect.eq(lobby.setAccess(d, true), nil)
	expect.eq(lobby.openListing(d, MEMBERS), nil)
	expect.eq(lobby.setPitch(d, { variant = "other" }), nil, "never changed")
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
