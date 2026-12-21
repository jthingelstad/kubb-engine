-- A game mode's pitch (4.0.0; pitch/lobby "a game mode's pitch"), with the tests' own mode:
-- the document's `variant`, one a side, its own scenes, who may start, and a whole match
-- between two clients, each applying the other's actions, kept in the document and replayed.
import "session/api"
import "pitch/api"
import "tests/lua/session/testmode"
tw.web.session.useTune("pointer")
local json, session, trust, lobby = tw.web.json, tw.web.session, tw.web.trust, tw.shared.lobby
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

test("two clients play a whole match on a shared pitch, and it replays", function()
	local d = lobby.setOptions(pitchDoc("ledger"), { variantOptions = { target = 2 } })
	local lu = lobby.lineup(d, MEMBERS)
	local setup = json.decode(json.encode(lobby.matchOptions(d, lu, 4242, START)))
	expect.eq(setup.variant, "tally")
	expect.eq(setup.scene, "ledger")
	setup.maxTurns = 12
	local a = session.newFromSetup(setup)
	local b = session.restore(a:snapshot(), nil, { strict = true, names = "check" })
	expect.truthy(session.startCheck(a:snapshot()))
	d = lobby.startMatch(d, { snap = a:snapshot(), hash = a:hash(), players = lu.players, cpu = lu.cpu, host = "m1",
		setup = setup, members = MEMBERS })
	expect.eq(d.match.setup.variantRev, 3)
	local ctx = { host = "m1", teams = { A = { "m1" }, B = { "m2" } }, connected = { "m1", "m2" } }
	local n = 0
	local function send(from, act)
		act = json.decode(json.encode(act))
		local s, o = a, b
		if from == "m2" then s, o = b, a end
		expect.truthy(s:apply(act).ok ~= false)
		expect.truthy(trust.apply(o, act, { from = from, ctx = ctx }).ok ~= false, "taken by the other")
		expect.eq(o:hash(), s:hash())
		n = n + 1
		d = lobby.commitAction(d, { n = d.n, seq = n, snap = s:snapshot(), hash = s:hash(), action = act, over = s.phase == "over" })
		expect.truthy(d, "committed")
	end
	local id = { A = "m1", B = "m2" }
	while a.phase ~= "over" do
		local need = a:need()
		if need.kind == "togo" then
			local side = need.owe[1]
			local act = a:togoCpuAction(side)
			act.cpu = nil
			send(id[side], act)
		elseif need.kind == "variant" then
			expect.eq(tw.shared.seats.actorsFor(json.decode(json.encode(need)), ctx)[1], id[need.side])
			send(id[need.side], { type = "variant", act = "choose", throw = "first" })
		elseif need.kind == "raise" then
			send(id[need.side], { type = "raise" })
		elseif need.kind == "punish" then
			send(id[need.side], { type = "punish", x = need.cursor.x, y = need.cursor.y })
		else
			local s = need.side == "A" and a or b
			local ts = s.ts
			local c = tw.autothrow.choose(s.setup, tw.autothrow.rng(n), 1)
			tw.web.throw.showAim(ts, c)
			local L, how = tw.web.throw.cpuLaunch(ts, c)
			ts.playerX, ts.playerY = c.x, c.y
			send(id[need.side], s:throwAction(L, how, { back = c.swing.back, stop = c.swing.releaseAngle, verdicts = L }))
		end
	end
	expect.eq(a:need().variant.name, "Tally")
	local rep = lobby.replayOf(d.match)
	expect.truthy(lobby.isReplay(rep))
	local r = tw.web.replay.new { setup = rep.setup, h0 = rep.h0, log = rep.log, names = "check", document = true }
	local info = r:finish()
	expect.truthy(not info.differs, "the replay agrees")
	expect.eq(r:document().variant, "tally")
	expect.eq(tw.web.badgefacts.of { setup = rep.setup, log = rep.log, h0 = rep.h0, date = "2026-12-21", where = "pitch" }.ok, false)
end)
