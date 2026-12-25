-- Every game mode the engine carries (modes/list), and the tests' own, played whole on a shared
-- pitch (4.0.0): two people's clients, each applying the other's actions as live play does, the
-- match kept in the document, then replayed, and its facts read. A new mode is covered by being
-- listed. The people throw on the dial, and act for the mode as its computer does.
import "session/api"
import "pitch/api"
import "tests/lua/session/testmode"
import "tests/lua/session/testgames"
tw.web.session.useTune("pointer")
local json, session, trust, lobby = tw.web.json, tw.web.session, tw.web.trust, tw.shared.lobby
local START = { year = 2026, month = 12, day = 21, hour = 12, min = 0 }
local ID = { A = "m1", B = "m2" }
local function member(id, name)
	return { id = id, me = { name = name, level = "pro", engine = tw.engine.version, features = lobby.features() } }
end
local MEMBERS = { member("m1", "Alex"), member("m2", "Sam") }

-- A person's baton on the dial at the plan's power and release (test_trust's `dial`), thrown on
-- their own client: the action it made and applied there. `short` swings well under the power
-- asked, so that some throws miss: a mode may let a side throw until it does.
local function dial(s, short)
	local sol = s.ts.sol
	local back = (sol.powerLo + sol.powerHi) / 2 * (short and 0.6 or 1)
	local arms = { 0, -5 }
	local function sweep(from, to, dps)
		local step = (to > from and 1 or -1) * dps / 60
		local a = from
		while a ~= to do
			a = a + step
			if (step > 0 and a > to) or (step < 0 and a < to) then a = to end
			arms[#arms + 1] = a
		end
	end
	sweep(-5, -back, 400)
	sweep(-back, sol.release, 2400)
	for _ = 1, 8 do arms[#arms + 1] = sol.release end
	for _, a in ipairs(arms) do
		local o = s:frame { dt = 1 / 60, arm = a }
		if o.action or o.held then return assert(o.action, "held") end
	end
	error("no release")
end

-- The side a snapshot says the match waits on, as a service without the engine reads it
-- (docs/MODES.md "Whose turn it is, from a snapshot"). Both sides here are people.
local function waitsOn(text)
	local d = json.decode(text)
	local g = d.save.game
	if g.phase == "over" then return nil end
	if d.togo then
		local owe = {}
		for _, side in ipairs { "A", "B" } do
			if not d.togo[side] and not (d.togo.commits or {})[side] then owe[#owe + 1] = side end
		end
		return #owe == 1 and owe[1] or nil
	end
	if g.phase == "raise" or g.phase == "punish" then return g.defender end
	return g.variant.wait or g.attacker
end

local list = {}
for _, id in ipairs(tw.modes.ids()) do
	for _, e in ipairs(tw.modes.get(id).games or { {} }) do list[#list + 1] = { id, e.id } end
	-- and once with every option a player can pick at its last choice (core/modes `choices`)
	local picked = {}
	for _, c in ipairs(tw.modes.get(id).choices or {}) do picked[c.id] = c.choices[#c.choices].value end
	if next(picked) then list[#list + 1] = { id, nil, picked } end
end

for _, x in ipairs(list) do
	local variant, game, picked = x[1], x[2], x[3]
	-- a race (everyone at once) has its own shared-pitch test: test_mode_speed_race.lua
	if tw.modes.get(variant, game).play == "race" then goto continue end
	test("two people play a whole match of " .. variant .. (game and " " .. game or "")
		.. (picked and " with its options" or "") .. " on a shared pitch, and it replays", function()
		local def = tw.modes.get(variant, game)
		local d = lobby.setPitch(nil, { variant = variant })
		if game then d = lobby.setOptions(d, { game = game }) or d end
		if picked then d = lobby.setOptions(d, { variantOptions = picked }) end
		d = lobby.joinTeam(lobby.joinTeam(d, "m1", "A"), "m2", "B")
		local lu = lobby.lineup(d, MEMBERS)
		local setup = json.decode(json.encode(lobby.matchOptions(d, lu, 4242, START)))
		local a = session.newFromSetup(setup)
		local start = a:snapshot()
		local b = session.restore(start, nil, { strict = true, names = "check" })
		local h0 = a:hash()
		d = lobby.startMatch(d, { snap = start, hash = h0, players = lu.players, cpu = lu.cpu, host = "m1",
			setup = setup, members = MEMBERS })
		expect.eq(d.match.setup.variantRev, def.rev)
		expect.eq(json.encode(d.match.setup.variantOptions or json.null), json.encode(picked or json.null))
		-- (players: seats.actorsFor reads who a side's people are there)
		local ctx = { host = "m1", teams = { A = { "m1" }, B = { "m2" } }, connected = { "m1", "m2" },
			players = { A = { { id = "m1" } }, B = { { id = "m2" } } } }
		local n, log, acts, kinds = 0, {}, 0, {}
		-- `act` from `side`'s client: applied there already when `thrown`, then by the other's
		local function send(side, act, thrown)
			act = json.decode(json.encode(act))
			local s, o = a, b
			if side == "B" then s, o = b, a end
			if not thrown then
				local r = s:apply(act)
				expect.truthy(r.ok ~= false, r.why)
			end
			local t = trust.apply(o, act, { from = ID[side], ctx = ctx, check = true })
			expect.truthy(t.ok, t.why)
			expect.eq(o:hash(), s:hash())
			n = n + 1
			log[n] = { a = act, h = s:hash(), from = ID[side] }
			assert(n < 1500, "the match does not end")
		end
		-- (4.0.15) a resign with `now`, by either side, once in every phase the match gets to
		local ended = {}
		local function endsNow(need)
			local mode = a.m.game.variant.phase or ""
			local key = need.kind .. " " .. mode .. " " .. tostring(need.side)
			if ended[key] then return end
			ended[key] = true
			for _, side in ipairs { "A", "B" } do
				local s = session.restore(a:snapshot(), nil, { strict = true })
				local act = { type = "resign", side = side, now = true }
				expect.eq(trust.apply(s, act, { from = ID[side == "A" and "B" or "A"], ctx = ctx }).refused, "sender")
				local t = trust.apply(s, act, { from = ID[side], ctx = ctx, check = true })
				expect.truthy(t.ok, t.why)
				local other = side == "A" and "B" or "A"
				expect.eq(t.need.kind, "over", key); expect.eq(t.need.winner.winner, other)
				expect.eq(s.resignPending, nil); expect.eq(s.togo, nil); expect.eq(s.settle, nil)
				local end_ = s:snapshot()
				local again = session.restore(end_, nil, { strict = true, names = "check" })
				expect.eq(again:need().kind, "over", key .. ", restored")
				expect.eq(again:hash(), s:hash(), key)
				local l = { table.unpack(log) }
				l[#l + 1] = { a = act, h = s:hash(), from = ID[side] }
				local f = tw.web.badgefacts.ofMode { start = start, log = l, snap = end_, verify = true }
				expect.truthy(f.ok, f.why or f.step)
				expect.eq(f.seats[side].resigned, true); expect.eq(f.seats[side].result, "lost")
				expect.eq(f.seats[other].resigned, false); expect.eq(f.seats[other].result, "won")
				expect.eq(s:apply(act).why, "over")
			end
		end
		while a.phase ~= "over" do
			local need = a:need()
			endsNow(need)
			local waits = waitsOn(a:snapshot())
			if need.kind == "togo" then expect.eq(waits, #need.owe == 1 and need.owe[1] or nil)
			else expect.eq(waits, need.side, need.kind) end
			kinds[need.kind] = true
			local s = need.side == "B" and b or a
			if need.kind == "togo" then
				send(need.side, dial(s), true)
			elseif need.kind == "raise" then
				send(need.side, { type = "raise" })
			elseif need.kind == "punish" then
				send(need.side, { type = "punish", x = need.cursor.x, y = need.cursor.y })
			else
				local act = acts < 20 and s:variantAction() or nil
				if act then
					acts = acts + 1
					expect.eq(tw.shared.seats.actorsFor(json.decode(json.encode(need)), ctx)[1] or ID[need.side], ID[need.side])
					send(need.side, act)
				else
					acts = 0
					send(need.side, dial(s, n % 3 == 2), true)
				end
			end
		end
		expect.eq(waitsOn(a:snapshot()), nil)
		if variant == "tally" then
			for _, k in ipairs { "togo", "variant", "raise", "throw" } do expect.truthy(kinds[k], "a " .. k) end
		end
		local over = a:need()
		expect.eq(over.variant.name, def.name)
		expect.eq(over.variant.game, game)
		expect.eq(over.file, nil)
		local snap = a:snapshot()
		expect.eq(session.restore(snap, nil, { strict = true, names = "check" }):hash(), a:hash())
		local r = tw.web.replay.new { setup = setup, h0 = h0, log = log, names = "check", document = true }
		expect.truthy(not r:finish().differs, "the replay agrees")
		expect.eq(r:document().variant, variant)
		if picked then
			expect.eq(json.encode(lobby.backToLobby(r:document()).variantOptions), json.encode(picked), "the next game keeps them")
		end
		expect.eq(lobby.optionsOf(r:document()).game, game)
		local f = tw.web.badgefacts.ofMode { start = start, log = log, snap = snap, verify = true }
		expect.truthy(f.ok, f.why or f.step)
		expect.eq(f.game, game)
		expect.eq(f.winner, a.m.game.winner)
		for _, side in ipairs { "A", "B" } do
			-- what a service pays by, whatever the mode
			local x = f.seats[side]
			expect.eq(x.result, f.winner == side and "won" or f.winner and "lost" or "tied")
			expect.eq(x.how, f.how)
			expect.eq(x.resigned, false)
			expect.eq(x.vsBot, nil, "two people")
			if def.facts then expect.truthy(def.facts(a, side), "the mode's own") end
		end
		expect.eq(tw.web.badgefacts.of({ setup = setup, log = log, h0 = h0, date = "2026-12-21", where = "pitch" }).ok, false)
	end)
	::continue::
end

test("a resign with `now` clears one that waits, leaves a swing in the air, and is not Kubb's", function()
	local function new(variant)
		return session.newFromSetup { seed = 7, start = START, variant = variant,
			teams = { A = { name = "Alex", players = { { name = "Alex", key = "m1" } } },
				B = { name = "Sam", players = { { name = "Sam", key = "m2" } } } } }
	end
	local s = new("power")
	local side = s:need().side
	local far = side == "A" and "B" or "A"
	s:apply { type = "resign", side = far }
	expect.eq(s:need().resignPending, far, "without `now` it waits, as before")
	-- the thrower's client is mid-swing when the other side gives up
	for _, arm in ipairs { 0, -5, -20, -40 } do s:frame { dt = 1 / 60, arm = arm } end
	expect.truthy(s:apply({ type = "resign", side = far, now = true }).ok)
	expect.eq(s:need().kind, "over"); expect.eq(s:need().resignPending, nil)
	-- on its own turn too; without `now` the snapshot is every 4.0 engine's, the other's kept
	for _, now in ipairs { true, false } do
		local o = new("power")
		o:apply { type = "resign", side = far }
		o:apply { type = "resign", side = side, now = now or nil }
		expect.eq(o.phase, "over"); expect.eq(o.m.game.winner, far)
		expect.eq(o.resignPending, not now and far or nil)
	end
	for _, arm in ipairs { -20, 0, 10 } do expect.eq(s:frame({ dt = 1 / 60, arm = arm }).action, nil) end
	expect.eq(#s.m.game.sheet.turns[1].batons, 0, "no baton is counted that was not thrown")
	local k = new(nil)
	side = k:need().side
	far = side == "A" and "B" or "A"
	k:apply { type = "resign", side = far, now = true }
	expect.eq(k.phase, "throw"); expect.eq(k.resignPending, far)
	local has = {}
	for _, f in ipairs(lobby.features()) do has[f] = true end
	expect.eq(has.resignNow, true)
end)
