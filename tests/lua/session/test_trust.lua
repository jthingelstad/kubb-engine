-- A shared match you do not have to trust (1.5.0; session/trust.lua, docs/SESSION.md "A
-- shared match you do not have to trust"): the checked apply (who sent it, the dial, the
-- computer's own throw), the rebuild from the log, the snapshot that names its engine and
-- holds its shape, the blind throw to go and the computer's reasons. Each attack a security
-- review proved against 1.4 (a throw and a resignation for the other team, a throw off the
-- dial, a forged computer throw, a forged finished match, an impossible board, a baton to go
-- seen before the other side chose) is here as a refusal, beside honest play passing.
import "session/session"
import "session/json"
import "session/check"
import "session/trust"
import "session/api"
import "core/autothrow"
import "core/togo"
tw.web.session.useTune("pointer")
local session, json, check, trust = tw.web.session, tw.web.json, tw.web.check, tw.web.trust
local autothrow, togo = tw.autothrow, tw.togo

local START = { year = 2026, month = 11, day = 28, hour = 10, min = 0 }
local ANN, BO, WATCHER = "memberAnn01", "memberBo002", "watcher0001"
local SALT_A, SALT_B = string.rep("a1", 16), string.rep("b2", 16)

local function copy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = copy(x) end
	return out
end
local function J(v) return json.decode(json.encode(v)) end

-- A pitch's match: two people with their member ids as keys (pitch matchOptions), or Ann
-- against the computer.
local function setup(o)
	o = o or {}
	local teams = { A = { name = "Oak", players = { { name = "Ash", key = ANN } } },
		B = { name = "Elm", players = { { name = "Rowan", key = BO } } } }
	if o.cpu then teams.B = nil end
	return { seed = o.seed or 21, start = START, teams = teams, cpu = o.cpu, togo = o.togo, togoBlind = o.blind,
		maxTurns = o.maxTurns, raising = o.raising or "hand", computer = o.computer }
end
local function newMatch(o)
	local x = copy(setup(o))
	x.mode = "match"
	return session.new(x)
end

-- A person's throw on the dial at the plan's power and release (test_turnspin's), on
-- session s: the frame's result, the action applied there.
local function sweep(from, to, dps)
	local out, a = {}, from
	local step = (to > from and 1 or -1) * dps / 60
	while a ~= to do
		a = a + step
		if (step > 0 and a > to) or (step < 0 and a < to) then a = to end
		out[#out + 1] = a
	end
	return out
end
local function dial(s, over)
	local sol = s.ts.sol
	local back = (sol.powerLo + sol.powerHi) / 2 + (over or 0) * (sol.powerHi - sol.powerLo)
	local arms = { 0, -5 }
	for _, a in ipairs(sweep(-5, -back, 400)) do arms[#arms + 1] = a end
	for _, a in ipairs(sweep(-back, sol.release, 2400)) do arms[#arms + 1] = a end
	for _ = 1, 8 do arms[#arms + 1] = sol.release end
	for _, a in ipairs(arms) do
		local o = s:frame { dt = 1 / 60, arm = a }
		if o.action or o.held then return o end
	end
	error("no release")
end

-- The next action of match session X, made as the member who would send it (applied in X):
-- { a, from }. The computer's throw is the host's (host).
local function step(X, host)
	local n = X:need()
	if n.kind == "throw" and n.cpu then
		local a = check.cpuAction(X)
		X:apply(J(a))
		return { a = a, from = host }
	elseif n.kind == "throw" then
		local o = dial(X)
		return { a = o.action, from = n.setup.thrower.key }
	elseif n.kind == "raise" then
		local a = { type = "raise" }
		X:apply(a)
		return { a = a, from = (n.side == "A") and ANN or BO }
	elseif n.kind == "punish" then
		local a = { type = "punish", x = n.cursor.x, y = n.cursor.y }
		X:apply(a)
		return { a = a, from = (n.side == "A") and ANN or BO }
	elseif n.kind == "togo" then
		local side = n.side
		local o = dial(X)
		return { a = o.action, from = side == "A" and ANN or BO }
	end
	return nil
end

-- ---------- who sent it ----------

test("a throw for the other side is refused before anything changes; the side's own passes", function()
	local X, Y = newMatch {}, newMatch {}
	local ctx = { host = BO }
	expect.eq(Y:need().side, "A")
	local e = step(X, BO)
	local h = Y:hash()
	local r = trust.apply(Y, e.a, { from = BO .. "x", ctx = ctx })
	expect.eq(r.ok, false)
	expect.eq(r.refused, "sender")
	expect.eq(r.why, "not a player of this match")
	-- B (not the host here) throws A's baton
	local r2 = trust.apply(Y, e.a, { from = BO, ctx = { host = "someoneElse" } })
	expect.eq(r2.ok, false)
	expect.eq(r2.why, "a throw for the other side")
	expect.eq(Y:hash(), h, "refused: the match as it was")
	-- an observer
	expect.eq(trust.apply(Y, e.a, { from = WATCHER, ctx = ctx }).why, "not a player of this match")
	-- A's own
	local ok = trust.apply(Y, e.a, { from = ANN, ctx = ctx, check = true })
	expect.truthy(ok.ok, ok.why)
	expect.eq(Y:hash(), X:hash())
end)

test("the review's king throw: B's baton at the king sent by A is refused", function()
	-- p4: A plays honestly until B attacks, then sends B's throw itself
	local X, Y = newMatch { seed = 7 }, newMatch { seed = 7 }
	local ctx = { host = "hostMember1" }
	local guard = 0
	while X:need().kind ~= "throw" or X:need().side ~= "B" do
		local e = step(X, "hostMember1")
		expect.truthy(trust.apply(Y, e.a, { from = e.from, ctx = ctx, check = true }).ok)
		guard = guard + 1
		assert(guard < 40, "B never throws")
	end
	local e = step(X, "hostMember1")
	local r = trust.apply(Y, e.a, { from = ANN, ctx = ctx })
	expect.eq(r.ok, false)
	expect.eq(r.why, "a throw for the other side")
end)

test("a resignation for the other team is refused; one's own team's is taken", function()
	-- p3: the attacker resigns for the other side, at once or pending
	local Y = newMatch {}
	local ctx = { host = ANN }
	local h = Y:hash()
	local r = trust.apply(Y, { type = "resign", side = "B" }, { from = ANN, ctx = ctx })
	expect.eq(r.ok, false)
	expect.eq(r.why, "a resignation for a side the sender is not on")
	expect.eq(Y.resignPending, nil)
	-- no side: the side throwing (A) is the one resigning, and B is not on it
	expect.eq(trust.apply(Y, { type = "resign" }, { from = BO, ctx = ctx }).why,
		"a resignation for a side the sender is not on")
	-- the host stands in for nobody's resignation
	expect.eq(trust.apply(Y, { type = "resign", side = "B" }, { from = ANN, ctx = { host = ANN } }).ok, false)
	expect.eq(Y:hash(), h)
	local own = trust.apply(Y, { type = "resign", side = "B" }, { from = BO, ctx = ctx })
	expect.truthy(own.ok)
	expect.eq(Y.resignPending, "B")
end)

test("a raise or a punishment kubb is the defending side's (or the host's)", function()
	local X, Y = newMatch { seed = 5 }, newMatch { seed = 5 }
	local ctx = { host = "hostMember1" }
	local seen = false
	for _ = 1, 200 do
		local n = X:need()
		if n.kind == "over" then break end
		if n.kind == "raise" then
			local other = n.side == "A" and BO or ANN
			local r = trust.apply(Y, { type = "raise" }, { from = other, ctx = ctx })
			expect.eq(r.ok, false)
			expect.eq(r.why, "a raise for the other side")
			expect.truthy(trust.apply(Y, { type = "raise" }, { from = "hostMember1", ctx = ctx }).ok)
			X:apply { type = "raise" }
			seen = true
			break
		end
		local e = step(X, "hostMember1")
		expect.truthy(trust.apply(Y, e.a, { from = e.from, ctx = ctx, check = true }).ok)
	end
	expect.truthy(seen, "a raise came up")
	expect.eq(Y:hash(), X:hash())
end)

test("the computer's throw: the host's, or exactly the engine's own; a forged one is refused", function()
	local X, Y = newMatch { cpu = "B", seed = 9 }, newMatch { cpu = "B", seed = 9 }
	local ctx = { host = ANN }
	while X:need().kind ~= "throw" or not X:need().cpu do
		local e = step(X, ANN)
		expect.truthy(trust.apply(Y, e.a, { from = e.from, ctx = ctx, check = true }).ok)
	end
	local want = check.cpuAction(Y)
	-- from a member who is not the host, unchecked: refused
	local r = trust.apply(Y, want, { from = WATCHER, ctx = ctx })
	expect.eq(r.why, "not a player of this match")
	local r1 = trust.apply(Y, want, { from = ANN, ctx = { host = "newHost001" } })
	expect.eq(r1.why, "the computer's throw is the host's")
	-- forged by the host: the live check makes it again and compares
	local forged = copy(want)
	forged.launch.speed = forged.launch.speed * 1.1
	local r2 = trust.apply(Y, forged, { from = ANN, ctx = ctx, check = true })
	expect.eq(r2.ok, false)
	expect.eq(r2.refused, "computer")
	expect.truthy(r2.why:find("launch.speed", 1, true), r2.why)
	-- the very throw, relayed by a player who is not the host (the host changed): taken
	local r3 = trust.apply(Y, want, { from = ANN, ctx = { host = "newHost001" }, check = true })
	expect.truthy(r3.ok, r3.why)
end)

-- ---------- the dial ----------

test("a live throw off the dial is refused; honest dial throws pass", function()
	-- p4's search: a speed and swivel no swing of the plan gives
	local X, Y = newMatch {}, newMatch {}
	local e = step(X, BO)
	local forged = copy(e.a)
	forged.launch.speed = forged.launch.speed * 1.37
	local h = Y:hash()
	local r = trust.apply(Y, forged, { from = ANN, ctx = { host = BO }, check = true })
	expect.eq(r.ok, false)
	expect.eq(r.refused, "dial")
	expect.eq(Y:hash(), h)
	-- unchecked it is taken (1.4's behaviour, for a client that does not ask)
	local Z = newMatch {}
	expect.truthy(trust.apply(Z, forged, { from = ANN, ctx = { host = BO } }).ok)
	-- honest throws for a whole short match
	local X2, Y2 = newMatch { maxTurns = 4 }, newMatch { maxTurns = 4 }
	for _ = 1, 300 do
		if X2:need().kind == "over" then break end
		local e2 = step(X2, BO)
		local r2 = trust.apply(Y2, e2.a, { from = e2.from, ctx = { host = BO }, check = true })
		expect.truthy(r2.ok, r2.why)
	end
	expect.eq(X2:need().kind, "over")
	expect.eq(Y2:hash(), X2:hash())
end)

-- ---------- rebuild instead of adopt ----------

test("replay and rebuild start from a private copy of the match setup", function()
	local options = setup()
	options.start = copy(START)
	local before = json.encode(options)
	local snapshot = newMatch():snapshot()
	local d = { setup = options, log = {} }
	local played = tw.web.replay.new(d)
	local rebuilt = trust.rebuild(d)
	expect.eq(played.s:snapshot(), snapshot)
	expect.eq(rebuilt:snapshot(), snapshot)
	expect.eq(json.encode(options), before)
	played.s.opts.start.year = 2027
	rebuilt.opts.start.month = 12
	expect.eq(json.encode(options), before)
end)

-- An honest log: { a, from, h } after each, from a match played by X.
local function honestLog(o, n)
	local X = newMatch(o)
	local log = {}
	for _ = 1, n or 400 do
		if X:need().kind == "over" then break end
		local e = step(X, ANN)
		e.h = X:hash()
		log[#log + 1] = e
	end
	return X, log
end

test("rebuild: an honest log gives the actor's hash; a forged head is not verified", function()
	local X, log = honestLog({ cpu = "B", seed = 12, maxTurns = 3 })
	local s, r = trust.rebuild { setup = setup { cpu = "B", seed = 12, maxTurns = 3 }, log = log,
		ctx = { host = ANN }, head = { h = X:hash(), snap = X:snapshot() } }
	expect.truthy(r.ok, r.why)
	expect.eq(r.applied, #log)
	expect.eq(r.hash, X:hash())
	expect.truthy(r.verified)
	expect.eq(r.over, true)
	-- p7: the uploader writes "over, Team A won" after one baton
	local d = json.decode(log[1] and X:snapshot())
	d.save.game.phase, d.save.game.winner, d.save.game.how = "over", "A", "king"
	local forged = json.encode(d)
	local _, r2 = trust.rebuild { setup = setup { cpu = "B", seed = 12, maxTurns = 3 }, log = { log[1] },
		ctx = { host = ANN }, head = { h = session.fnv(forged), snap = forged } }
	expect.eq(r2.verified, false)
	expect.eq(r2.over, false)
end)

test("rebuild: a start that is not a match's first is refused, whatever head comes with it", function()
	-- Codex on the pull request: a forged finished match handed as the start, an empty log
	-- and itself as the head
	local X = honestLog({ cpu = "B", seed = 12, maxTurns = 3 })
	local d = json.decode(X:snapshot())
	local forged = json.encode(d)
	local ok, why = pcall(trust.rebuild, { start = forged, log = {}, ctx = { host = ANN },
		head = { h = session.fnv(forged), snap = forged } })
	expect.eq(ok, false)
	expect.truthy(tostring(why):find("not a start", 1, true), tostring(why))
	-- a real start passes
	local start = newMatch { cpu = "B", seed = 12, maxTurns = 3 }:snapshot()
	local _, r = trust.rebuild { start = start, log = {}, ctx = { host = ANN } }
	expect.truthy(r.ok)
end)

test("rebuild: a refused action puts the match out of step at the last good action", function()
	local X, log = honestLog({ seed = 13 }, 12)
	local bad = copy(log)
	-- the fifth action sent by the other side
	bad[5].from = bad[5].from == ANN and BO or ANN
	local s, r = trust.rebuild { setup = setup { seed = 13 }, log = bad, ctx = { host = "hostMember1" } }
	expect.eq(r.ok, false)
	expect.eq(r.outOfStep, true)
	expect.eq(r.refusedAt, 4)
	expect.eq(r.applied, 4)
	expect.eq(r.refused, "sender")
	expect.eq(r.hash, log[4].h, "the state after the last good action")
	-- a forged throw in the log
	local bad2 = copy(log)
	bad2[3].a.launch.speed = bad2[3].a.launch.speed * 1.37
	local _, r2 = trust.rebuild { setup = setup { seed = 13 }, log = bad2, ctx = { host = "hostMember1" } }
	expect.eq(r2.refusedAt, 2)
	expect.eq(r2.refused, "dial")
	expect.eq(r2.hash, log[2].h)
	-- an entry whose hash is not the engine's: taken, but out of step there
	local bad3 = copy(log)
	bad3[6].h = "00000000"
	local _, r3 = trust.rebuild { setup = setup { seed = 13 }, log = bad3, ctx = { host = "hostMember1" } }
	expect.eq(r3.differsAt, 5)
	expect.eq(r3.applied, #log)
	expect.eq(r3.outOfStep, true)
	-- a start whose hash is not h0
	local _, r4 = trust.rebuild { setup = setup { seed = 13 }, h0 = "12345678", log = log, ctx = { host = "h" } }
	expect.eq(r4.h0ok, false)
	expect.eq(r4.applied, 0)
	-- the start as a snapshot, the pitch's h0
	local start = newMatch { seed = 13 }:snapshot()
	local _, r5 = trust.rebuild { start = start, h0 = session.fnv(start), log = log, ctx = { host = "hostMember1" } }
	expect.truthy(r5.ok, r5.why)
	expect.eq(r5.hash, X:hash())
end)

test("kubbCall rebuild with use: the rebuilt match is the session", function()
	local X, log = honestLog({ seed = 14 }, 6)
	local function call(m, a)
		local r = json.decode(kubbCall(m, json.encode(a)))
		assert(not r.error, r.error)
		return r
	end
	call("new", (function() local o = copy(setup { seed = 14 }); o.mode = "match"; return o end)())
	local r = call("rebuild", { setup = setup { seed = 14 }, log = log, ctx = { host = "hostMember1" }, use = true })
	expect.truthy(r.ok)
	expect.eq(call("hash").hash, X:hash())
end)

-- ---------- the snapshot names its engine and holds its shape ----------

test("the snapshot names its engine; another engine's, an old one and a forged board are refused", function()
	local s = newMatch {}
	local d = json.decode(s:snapshot())
	expect.eq(d.v, 1)
	expect.eq(d.engine.name, "kubb-engine")
	expect.eq(d.engine.match, session.matchEngine)
	local function refused(x, find)
		local ok, why = pcall(session.restore, json.encode(x), nil, { strict = true })
		expect.eq(ok, false)
		if find then expect.truthy(tostring(why):find(find, 1, true), tostring(why)) end
	end
	local v1 = copy(d); v1.engine = nil
	refused(v1, "engine 1.4 or older")
	local other = copy(d); other.engine.match = "1.4"
	refused(other, "restore it on 1.4")
	local name = copy(d); name.engine.name = "kubb-clone"
	refused(name, "another engine")
	-- p7's impossible board: B's base kubbs out at turn 1
	local board = copy(d)
	for _, id in ipairs { "b1", "b2", "b3", "b4", "b5" } do
		board.save.game.kubbs[id].pose.standing = false
		board.save.game.kubbs[id].where = "out"
	end
	refused(board, "base kubb b")
	local phase = copy(d); phase.save.game.phase = "victory"
	refused(phase, "phase")
	local win = copy(d); win.save.game.winner = "A"
	refused(win, "winner")
	local nine = copy(d); nine.save.game.kubbs.b5 = nil
	refused(nine, "kubbs")
	local side = copy(d); side.side = "C"
	refused(side, "side")
	local junk = copy(d); junk.extra = 1
	refused(junk, "never writes")
	-- not strict: an unknown top-level field passes, the rest is still held
	expect.truthy(pcall(session.restore, json.encode(junk)))
	expect.eq(pcall(session.restore, json.encode(board)), false)
	-- a number that is not finite (JSON cannot carry one: a decoded table can)
	local inf = copy(d); inf.save.game.king.pose.x = math.huge
	expect.eq(pcall(session.restore, inf), false)
	-- and the snapshot itself restores to the same bytes
	expect.eq(session.restore(s:snapshot(), nil, { strict = true }):snapshot(), s:snapshot())
end)

test("engineVersion names the engine, its match and what it offers", function()
	local r = json.decode(kubbCall("engineVersion", ""))
	expect.eq(r.name, "kubb-engine")
	expect.eq(r.match, session.matchEngine)
	expect.eq(r.snapshotVersion, 1)
	local f = {}
	for _, x in ipairs(r.features) do f[x] = true end
	expect.truthy(f.applyFrom and f.rebuild and f.togoBlind and f.reasons)
end)

-- ---------- the blind throw to go ----------

test("the blind throw to go: commit, then reveal; the second side never sees the first's baton", function()
	local X, Y = newMatch { togo = true, blind = true, seed = 31 }, newMatch { togo = true, blind = true, seed = 31 }
	local ctx = { host = ANN }
	expect.eq(X.opts.togoBlind, true)
	-- A's release is held, not an action
	X:setControl { sides = { "A" }, cpu = true }
	local o = dial(X)
	expect.eq(o.action, nil)
	expect.eq(o.held.side, "A")
	local sa = X:togoSeal(SALT_A)
	expect.truthy(sa.ok, sa.why)
	expect.eq(sa.action.type, "togoCommit")
	expect.eq(#sa.action.commit, 64)
	expect.eq(sa.reveal.type, "togoReveal")
	-- what B receives first: the commitment, which says nothing of the baton
	local rc = trust.apply(Y, J(sa.action), { from = ANN, ctx = ctx })
	expect.truthy(rc.ok, rc.why)
	expect.eq(Y:need().blind.committed.A, true)
	-- A cannot reveal before B has committed
	local early = trust.apply(Y, J(sa.reveal), { from = ANN, ctx = ctx, check = true })
	expect.eq(early.ok, false)
	expect.eq(early.why, "waiting for the other side's commitment")
	expect.eq(X:need().reveal[1], nil)
	-- the open form is refused in a blind match
	local open = json.decode(sa.reveal.baton)
	expect.eq(trust.apply(Y, open, { from = ANN, ctx = ctx }).why, "blind: commit, then reveal")
	-- B commits on its own client
	local B = session.restore(Y:snapshot(), { sides = { "B" }, cpu = false })
	expect.eq(B:need().side, "B")
	local ob = dial(B, 1) -- a band longer than A's: no tie
	expect.eq(ob.held.side, "B")
	local sb = B:togoSeal(SALT_B)
	expect.truthy(sb.ok, sb.why)
	-- a commitment for the other side, or twice, is refused
	expect.eq(trust.apply(Y, J(sb.action), { from = ANN, ctx = { host = BO } }).why, "a baton to go for the other side")
	expect.truthy(trust.apply(Y, J(sb.action), { from = BO, ctx = ctx }).ok)
	expect.eq(trust.apply(Y, J(sb.action), { from = BO, ctx = ctx }).why, "committed")
	X:apply(J(sb.action))
	expect.eq(X:need().reveal[1], "A")
	-- a reveal that is not the baton committed: another baton, another salt
	local bent = json.decode(sa.reveal.baton)
	bent.launch.speed = bent.launch.speed * 1.02
	local lie = J(sa.reveal)
	lie.baton = json.encode(bent)
	expect.eq(trust.apply(Y, lie, { from = ANN, ctx = ctx }).why, "not the baton committed")
	local salty = J(sa.reveal)
	salty.salt = string.rep("c3", 16)
	expect.eq(trust.apply(Y, salty, { from = ANN, ctx = ctx }).why, "not the baton committed")
	-- the reveals, in either order
	local h0 = Y:hash()
	expect.truthy(trust.apply(Y, J(sb.reveal), { from = BO, ctx = ctx, check = true }).ok)
	local last = trust.apply(Y, J(sa.reveal), { from = ANN, ctx = ctx, check = true })
	expect.truthy(last.ok, last.why)
	expect.truthy(last.recording)
	expect.eq(Y:need().kind, "throw")
	expect.truthy(Y:hash() ~= h0)
	-- the actor's own session agrees
	X:apply(J(sb.reveal))
	X:apply(J(sa.reveal))
	expect.eq(X:hash(), Y:hash())
end)

test("the blind throw to go against the computer: the engine's baton after the person's reveal", function()
	local X = newMatch { togo = true, blind = true, cpu = "B", seed = 32 }
	local o = dial(X)
	expect.eq(o.held.side, "A")
	local s = X:togoSeal(SALT_A)
	expect.truthy(s.ok)
	expect.eq(X:need().reveal[1], "A", "the computer commits nothing")
	local Y = newMatch { togo = true, blind = true, cpu = "B", seed = 32 }
	expect.truthy(trust.apply(Y, J(s.action), { from = ANN, ctx = { host = ANN } }).ok)
	local r = trust.apply(Y, J(s.reveal), { from = ANN, ctx = { host = ANN }, check = true })
	expect.truthy(r.ok, r.why)
	expect.truthy(r.recording)
	X:apply(J(s.reveal))
	expect.eq(X:hash(), Y:hash())
	-- a blind match's snapshot mid-round keeps the commitments, and restores
	local Z = newMatch { togo = true, blind = true, seed = 33 }
	dial(Z)
	Z:togoSeal(SALT_A)
	local snap = Z:snapshot()
	expect.truthy(snap:find("\"commits\"", 1, true))
	expect.eq(session.restore(snap, nil, { strict = true }):snapshot(), snap)
	-- a seal with a weak salt is refused
	local W = newMatch { togo = true, blind = true, seed = 34 }
	dial(W)
	expect.eq(W:togoSeal("abc").ok, false)
end)

-- (4.0.15) docs/SESSION.md "A lost baton to go"
test("a lost baton to go: taken back before the other side commits, and thrown again", function()
	local ctx = { host = ANN }
	local o = { togo = true, blind = true, seed = 31 }
	local X, Y, B = newMatch(o), newMatch(o), newMatch(o)
	local start = Y:snapshot()
	local log = {}
	local function all(a, from)
		log[#log + 1] = { a = J(a), from = from }
		local r = trust.apply(Y, J(a), { from = from, ctx = ctx, check = true })
		expect.truthy(r.ok, r.why)
		return r
	end
	X:setControl { sides = { "A" } }
	B:setControl { sides = { "B" } }
	local back = { type = "togoRetract", side = "A", round = Y.togo.round }
	expect.eq(trust.apply(Y, J(back), { from = ANN, ctx = ctx }).why, "not committed")
	dial(X)
	local lost = X:togoSeal(SALT_A)
	all(lost.action, ANN)
	B:apply(J(lost.action))
	-- the client that threw it comes back without what opens it
	X = session.restore(Y:snapshot(), { sides = { "A" } }, { strict = true })
	expect.eq(X:need().side, nil)
	-- each refusal leaves the match as it was
	local h = Y:hash()
	local function refused(a, from, why)
		local r = trust.apply(Y, a, { from = from, ctx = { host = BO } })
		expect.eq(r.ok, false)
		expect.eq(r.why, why)
		expect.eq(Y:hash(), h)
	end
	refused(J(back), BO, "a baton to go for the other side") -- a host too
	refused({ type = "togoRetract", side = "A", round = 9 }, ANN, "not this round")
	refused({ type = "togoRetract", side = "C", round = 1 }, ANN, "no such side")
	refused({ type = "togoRetract", side = "B", round = 1 }, BO, "not committed")
	-- the other side's client is aiming: its baton stays as it is
	B:setTarget(0.3, 3.5, false)
	local aimed = B.ts.markerX
	all(back, ANN)
	B:apply(J(back))
	X:apply(J(back))
	expect.eq(Y:snapshot(), start, "as before the commitment")
	expect.eq(B.ts.markerX, aimed)
	expect.eq(#Y:need().owe, 2)
	-- thrown again; the baton lost opens nothing now
	expect.eq(X:need().side, "A")
	dial(X)
	local sa = X:togoSeal(SALT_B)
	all(sa.action, ANN)
	B:apply(J(sa.action))
	dial(B, 1)
	local sb = B:togoSeal(SALT_A)
	all(sb.action, BO)
	X:apply(J(sb.action))
	h = Y:hash()
	refused(J(back), ANN, "too late")
	refused({ type = "togoRetract", side = "B", round = 1 }, BO, "too late")
	refused(J(lost.reveal), ANN, "not the baton committed")
	all(sa.reveal, ANN)
	h = Y:hash()
	refused(J(back), ANN, "thrown")
	all(sb.reveal, BO)
	X:apply(J(sa.reveal)); X:apply(J(sb.reveal))
	expect.eq(X:hash(), Y:hash())
	h = Y:hash()
	refused(J(back), ANN, "no throw to go now")
	-- and the log plays again
	local s, r = trust.rebuild { start = start, log = log, ctx = ctx, head = { h = Y:hash(), snap = Y:snapshot() } }
	expect.truthy(r.ok, r.why)
	expect.eq(r.verified, true)
	expect.eq(s:hash(), Y:hash())
end)

test("a lost baton to go: once the other side is in it is given up, unless it is shown first", function()
	local ctx = { host = BO }
	-- a match both have committed in; `shown`: B has revealed too
	local function both(shown, o)
		o = o or {}
		o.togo, o.blind, o.seed = true, true, 31
		local s = newMatch(o)
		local out = { s = s, start = s:snapshot(), log = {} }
		function out.send(a, from)
			local r = trust.apply(s, J(a), { from = from, ctx = ctx, check = true })
			if r.ok then out.log[#out.log + 1] = { a = J(a), from = from, h = s:hash() } end
			return r
		end
		local X, B = newMatch(o), newMatch(o)
		X:setControl { sides = { "A" } }
		B:setControl { sides = { "B" } }
		dial(X)
		out.a = X:togoSeal(SALT_A)
		expect.truthy(out.send(out.a.action, ANN).ok)
		dial(B, 1)
		out.b = B:togoSeal(SALT_B)
		out.early = s:hash()
		expect.eq(out.send({ type = "togoForfeit", side = "A", round = 1 }, ANN).why, "too early")
		expect.eq(s:hash(), out.early)
		expect.truthy(out.send(out.b.action, BO).ok)
		if shown then expect.truthy(out.send(out.b.reveal, BO).ok) end
		return out
	end
	local give = { type = "togoForfeit", side = "A", round = 1 }
	for _, shown in ipairs { false, true } do
		local g = both(shown)
		local s = g.s
		local h = s:hash()
		local function refused(a, from, why)
			local r = g.send(a, from)
			expect.eq(r.ok, false)
			expect.eq(r.why, why)
			expect.eq(s:hash(), h)
		end
		refused(give, BO, "a baton to go for the other side") -- the host
		refused({ type = "togoForfeit", side = "A", round = 2 }, ANN, "not this round")
		refused({ type = "togoForfeit", side = "C", round = 1 }, ANN, "no such side")
		refused({ type = "togoRetract", side = "A", round = 1 }, ANN, "too late")
		if shown then refused({ type = "togoForfeit", side = "B", round = 1 }, BO, "thrown") end
		-- from the state a client that comes back is given
		local back = session.restore(s:snapshot(), { sides = { "A" } }, { strict = true, names = "check" })
		expect.truthy(back:apply(J(give)).ok)
		local r = g.send(give, ANN)
		expect.truthy(r.ok, r.why)
		expect.eq(r.recording, nil)
		expect.eq(r.need.kind, "throw"); expect.eq(r.need.side, "B"); expect.eq(r.need.turn, 1)
		expect.eq(s.m.game.firstBy, "throw to go: Team A forfeit")
		expect.eq(back:hash(), s:hash())
		expect.eq(session.restore(s:snapshot(), nil, { strict = true, names = "check" }):hash(), s:hash())
		-- the reveals that come late, its own and the other side's
		h = s:hash()
		refused(g.a.reveal, ANN, "no throw to go now")
		refused(g.b.reveal, BO, "no throw to go now")
		refused(give, ANN, "no throw to go now")
		expect.eq(s:apply(J(give)).why, "no throw to go")
		local _, out = trust.rebuild { start = g.start, log = g.log, ctx = ctx, head = { h = h, snap = s:snapshot() } }
		expect.truthy(out.ok, out.why)
		expect.eq(out.verified, true)
	end
	-- the baton found and shown first stands
	local g = both(false)
	expect.truthy(g.send(g.a.reveal, ANN).ok)
	expect.eq(g.send(give, ANN).why, "thrown")
	expect.truthy(g.send(g.b.reveal, BO).recording)
	expect.truthy(g.s.m.game.firstBy:find("Team A %d"))
	-- not committed, and not a blind match
	expect.eq(newMatch({ togo = true, blind = true, seed = 33 }):apply(J(give)).why, "not committed")
	expect.eq(newMatch({ togo = true, seed = 33 }):apply(J(give)).why, "not a blind throw to go")
	-- a later round's words
	local nc = tw.web.namecheck
	expect.truthy(nc.isTogoText(tw.togo.forfeitText("B", 3)))
	expect.eq(nc.isTogoText("throw to go: Team C forfeit"), false)
	expect.eq(nc.isTogoText("throw to go: Team A forfeit; 1 rounds"), false)
end)

test("a lost baton to go: against the computer, on one device, and only in a blind match", function()
	local X = newMatch { togo = true, blind = true, cpu = "B", seed = 32 }
	local h = X:hash()
	dial(X)
	expect.truthy(X:togoSeal(SALT_A).ok)
	expect.eq(X:need().reveal[1], "A")
	expect.eq(X:apply({ type = "togoForfeit", side = "A", round = 1 }).why, "too early", "it throws again instead")
	expect.truthy(X:apply({ type = "togoRetract", side = "A", round = 1 }).ok, "the computer has not thrown")
	expect.eq(X:hash(), h)
	expect.eq(X:need().reveal[1], nil)
	expect.eq(X:need().side, "A")
	-- both sides on one device: B's baton held for its seal stays held
	local Y = newMatch { togo = true, blind = true, seed = 33 }
	dial(Y)
	Y:togoSeal(SALT_A)
	dial(Y)
	expect.eq(Y.togoHeld.side, "B")
	expect.truthy(Y:apply({ type = "togoRetract", side = "A", round = 1 }).ok)
	expect.eq(Y.togoHeld.side, "B")
	expect.truthy(Y:togoSeal(SALT_B).ok)
	expect.eq(Y:need().side, "A")
	expect.eq(newMatch({ togo = true, seed = 33 }):apply({ type = "togoRetract", side = "A", round = 1 }).why,
		"not a blind throw to go")
	local has = {}
	for _, f in ipairs(tw.shared.lobby.features()) do has[f] = true end
	expect.eq(has.togoRetract, true); expect.eq(has.togoForfeit, true)
end)

test("the open throw to go stays for a match that is not blind: a baton for the other side is refused", function()
	local X, Y = newMatch { togo = true, seed = 35 }, newMatch { togo = true, seed = 35 }
	local e = step(X, ANN)
	expect.eq(e.a.type, "togo")
	expect.eq(trust.apply(Y, e.a, { from = BO, ctx = { host = "hostMember1" } }).why, "a baton to go for the other side")
	expect.truthy(trust.apply(Y, e.a, { from = ANN, ctx = { host = "hostMember1" }, check = true }).ok)
	-- a commitment in a match that is not blind
	expect.eq(Y:apply { type = "togoCommit", side = "B", round = 1, commit = string.rep("0", 64) }.why,
		"not a blind throw to go")
end)

-- ---------- the computer's reasons ----------

test("reasons: the computer's play, facts and sentence; nothing after a person's throw", function()
	local X = newMatch { cpu = "B", seed = 9 }
	local Y = newMatch { cpu = "B", seed = 9 }
	-- the decisions the host's engine made, as it made them
	local made = {}
	local decide = tw.cpu.decide
	tw.cpu.decide = function(...)
		local d = decide(...)
		made[#made + 1] = d
		return d
	end
	local seen, plays = 0, 0
	local ok, err = pcall(function()
		for _ = 1, 120 do
			local n = X:need()
			if n.kind == "over" then break end
			local before = #made
			local e = step(X, ANN)
			local d = made[before + 1]
			made = {}
			trust.apply(Y, e.a, { from = e.from, ctx = { host = ANN } })
			local r = Y:reasons()
			if n.kind == "throw" and n.cpu then
				seen = seen + 1
				expect.truthy(r, "reasons after the computer's throw")
				expect.eq(r.kind, d.kind)
				expect.eq(r.play, d.why.play)
				expect.eq(r.side, "B")
				if r.play then
					plays = plays + 1
					expect.eq(r.text, tw.cpu.text(d.why))
					expect.truthy(type(r.text) == "string" and #r.text > 0)
				end
			else
				expect.eq(r, nil, "no reasons after a person's action")
			end
		end
	end)
	tw.cpu.decide = decide
	assert(ok, err)
	expect.truthy(seen > 5)
	expect.truthy(plays > 0)
	-- never in the snapshot
	expect.eq(Y:snapshot():find("reasons", 1, true), nil)
	local api = json.decode(kubbCall("new", json.encode { mode = "match", seed = 3, start = START }))
	expect.truthy(api)
	expect.eq(kubbCall("reasons", ""), "{}")
end)
