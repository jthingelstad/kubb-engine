-- Hostile actions (1.4.2): in online play an action comes from another player, so the
-- session holds what it is given to the shapes it writes. Each refusal is a clean one, the
-- session exactly as it was (its snapshot and hash), and an honest action is applied as it
-- always was. A stamp (`at`) on every action goes through stampOf; a resignation names "A",
-- "B" or no side; a throw's numbers are finite and inside plain bounds before anything
-- changes; a baton to go keeps only the fields the engine reads; a replay's log has a cap;
-- the score sheet's headers cannot be closed early; a failed new keeps a replay read only.
import "session/session"
import "session/json"
import "session/replay"
import "session/namecheck"
import "core/autothrow"
import "core/notation"
import "session/api"
tw.web.session.useTune("pointer")
local session, json, replay, autothrow = tw.web.session, tw.web.json, tw.web.replay, tw.autothrow

local function call(method, a)
	local text = type(a) == "string" and a or json.encode(a)
	return json.decode(kubbCall(method, text))
end

local START = { year = 2026, month = 11, day = 22, hour = 9, min = 0 }

local function newMatch(extra)
	local o = { mode = "match", seed = 7, start = START, teams = { A = { name = "Team A" }, B = { name = "Team B" } } }
	for k, v in pairs(extra or {}) do o[k] = v end
	return session.new(o)
end

-- The computer's own choice for the throw set up, as an action a person's client could send
-- (scripted, through JSON): a throw every client accepts.
local function honestThrow(s)
	local a = autothrow.choose(s.setup, autothrow.rng(1000 + s.throws), tw.web.tune.throw.cpuScatter)
	tw.web.throw.cpuBegin(s.ts, a)
	local L, how = tw.web.throw.cpuLaunch(s.ts, a)
	s.ts.playerX, s.ts.playerY = a.x, a.y
	local act = s:throwAction(L, how, { scripted = true, back = a.swing and a.swing.back,
		stop = a.swing and a.swing.releaseAngle })
	return json.decode(json.encode(act))
end

local function copy(v)
	if type(v) ~= "table" then return v end
	local o = {}
	for k, x in pairs(v) do o[k] = copy(x) end
	return o
end

-- ---------- stamps ----------

test("hostile: a resignation with a junk stamp ends the match with no finish, and the match still answers", function()
	for _, at in ipairs { "garbage", { year = "x" }, { year = 2026, month = 13, day = 1, hour = 0, min = 0 },
		{ year = 1e300, month = 1, day = 1, hour = 0, min = 0 }, { year = 2026.5, month = 1, day = 1, hour = 0, min = 0 },
		{ year = 2026, month = 11, day = 22, hour = 24, min = 0 }, 42 } do
		local s = newMatch()
		local r = s:apply { type = "resign", side = s.m.game.attacker, at = at }
		expect.eq(r.ok, true, "the resignation is taken")
		expect.eq(s.phase, "over", "the match is over")
		expect.eq(s.finish, nil, "a junk stamp is no finish")
		expect.truthy(s:snapshot(), "the snapshot is made")
		expect.eq(s:need().kind, "over", "need answers")
		expect.truthy(not s:sheet().text:find("[End ", 1, true), "no End line")
	end
end)

test("hostile: an honest stamp on a resignation and a throw is kept exactly as before", function()
	local s = newMatch()
	local a = honestThrow(s)
	a.at = { year = 2026, month = 11, day = 22, hour = 9, min = 7 }
	s:apply(a)
	expect.eq(json.encode(s.finish), json.encode(a.at), "the throw's stamp is the finish")
	local s2 = newMatch()
	s2:apply { type = "resign", side = s2.m.game.attacker, at = { year = 2026, month = 11, day = 22, hour = 9, min = 30 } }
	expect.eq(s2.overInfo.winner.minutes, 30, "thirty minutes")
	expect.truthy(s2:sheet().text:find('[Duration "30m"]', 1, true), "the Duration line")
end)

test("hostile: a throw with a junk stamp is applied, the finish unchanged", function()
	local s = newMatch()
	local a = honestThrow(s)
	local clean = newMatch()
	clean:apply(copy(a))
	a.at = { year = 2026, month = 11, day = 22, hour = 9, min = "7" }
	local r = s:apply(a)
	expect.eq(r.ok, true, "applied")
	expect.eq(s.finish, nil, "no finish")
	expect.eq(s:hash(), clean:hash(), "the same match as the throw with no stamp")
end)

-- ---------- a resignation's side ----------

test("hostile: a resignation's side is A, B or none; anything else is refused, the match as it was", function()
	for _, side in ipairs { "C", 1, {}, { "A" }, true, "a" } do
		local s = newMatch()
		local before = s:hash()
		local r = s:apply { type = "resign", side = side }
		expect.eq(r.ok, false, "refused: " .. tostring(side))
		expect.eq(r.why, "no such side", "why")
		expect.eq(s:hash(), before, "the match as it was")
		expect.eq(s.resignPending, nil, "nothing pending")
	end
	local s = newMatch()
	local other = s.m.game.attacker == "A" and "B" or "A"
	expect.eq(s:apply({ type = "resign", side = other }).ok, true, "the other side's waits")
	expect.eq(s.resignPending, other, "pending")
	local s2 = newMatch()
	expect.eq(s2:apply({ type = "resign" }).ok, true, "no side: the side throwing")
	expect.eq(s2.phase, "over", "over")
end)

-- ---------- a throw's numbers ----------

local BAD = {
	{ "launch.speed", 1e300 }, { "launch.speed", -1e300 }, { "launch.speed", 1 / 0 }, { "launch.speed", 0 / 0 },
	{ "launch.speed", "12" }, { "launch.speed", false }, { "launch.loft", 1e300 }, { "launch.swivel", 0 / 0 },
	{ "launch.tilt", 1e12 }, { "launch.tumble", -1 / 0 }, { "launch.spin", "x" }, { "launch.wobble", 1e300 },
	{ "launch.noseDown", 1e300 }, { "launch.scatter", 0 / 0 }, { "stance.x", 1e9 }, { "stance.y", 0 / 0 },
	{ "target.x", 1e300 }, { "target.y", "8" }, { "target.on", {} }, { "swing.back", 1e300 },
	{ "verdicts.powerV", "x" }, { "verdicts.releaseV", 1e300 }, { "launch", "fast" }, { "stance", 3 },
	{ "swing", "high" }, { "verdicts", true },
}

local function set(a, path, v)
	local head, key = path:match("^(%w+)%.(%w+)$")
	if not head then a[path] = v return end
	if type(a[head]) ~= "table" then a[head] = {} end
	a[head][key] = v
end

test("hostile: a throw with a number no throw can have is refused, the session exactly as it was", function()
	local s = newMatch()
	local honest = honestThrow(s)
	local snap, hash = s:snapshot(), s:hash()
	for _, b in ipairs(BAD) do
		local a = copy(honest)
		set(a, b[1], b[2])
		local r = s:apply(a)
		expect.eq(r.ok, false, "refused: " .. b[1] .. " = " .. tostring(b[2]))
		expect.truthy(type(r.why) == "string", "a why")
		expect.eq(s:snapshot(), snap, "the snapshot as it was (" .. b[1] .. ")")
		expect.eq(s:hash(), hash, "the hash as it was")
		-- applyThrow called directly refuses before changing anything too
		local ok = pcall(s.applyThrow, s, a)
		expect.eq(ok, false, "applyThrow refuses")
		expect.eq(s:snapshot(), snap, "the snapshot as it was after applyThrow")
	end
	-- and the honest throw still goes in, the same as on a session that never saw the junk
	local r = s:apply(copy(honest))
	expect.eq(r.ok, true, "the honest throw")
	local fresh = newMatch()
	fresh:apply(copy(honest))
	expect.eq(s:hash(), fresh:hash(), "the same match")
end)

test("hostile: through kubbCall, an absurd launch comes back refused and the next call works", function()
	call("new", { mode = "match", seed = 7, start = START, teams = { A = { name = "Team A" }, B = { name = "Team B" } } })
	local h0 = call("hash", {}).hash
	local r = call("apply", '{"type":"throw","seq":0,"how":"baton","launch":{"speed":1e300,"loft":10,"swivel":0}}')
	expect.eq(r.ok, false, "refused")
	local r2 = call("apply", '{"type":"throw","seq":0,"how":"baton","launch":{"speed":1e999,"loft":10,"swivel":0}}')
	expect.eq(r2.ok, false, "infinity refused")
	expect.eq(call("hash", {}).hash, h0, "the hash as it was")
	expect.eq(call("need", {}).kind, "throw", "need answers")
end)

test("hostile: bounds far wider than any throw: a computer-against-computer match is unchanged", function()
	for _, seed in ipairs { 3, 11 } do
		local s = session.new { mode = "match", seed = seed, cpu = "both", start = START, maxTurns = 8 }
		s:setControl { sides = {}, cpu = true }
		local out = s:cpuPlay {}
		for _, st in ipairs(out.steps) do
			expect.eq(session.throwProblem(st.a), nil, "every computer throw passes")
		end
	end
end)

-- ---------- the throw to go ----------

local function togoMatch()
	return newMatch { togo = true }
end

local function honestTogo(s, side)
	local a = s:togoCpuAction(side)
	a.cpu = nil
	a.scripted = false
	a.input = "pointer"
	a.plan = { release = 30.0, tilt = 0.0 }
	a.verdicts = { powerV = 0, releaseV = 0, steady = true, sideV = 0 }
	a.at = { year = 2026, month = 11, day = 22, hour = 9, min = 1 }
	return json.decode(json.encode(a))
end

test("hostile: a baton to go keeps only the fields the engine reads; a strict restore takes the match", function()
	local s = togoMatch()
	expect.eq(s.phase, "togo", "the throw to go")
	local honest = honestTogo(s, "A")
	local clean = togoMatch()
	expect.eq(clean:apply(copy(honest)).ok, true, "the honest baton")
	local a = copy(honest)
	a.input = "<script>"
	a.plan.evil = "x"
	a.plan.release = 30.0
	a.launch.note = "x"
	a.stance.who = { "x" }
	a.target.on = nil
	a.verdicts.extra = "x"
	a.extra = "x"
	a.swing = a.swing or {}
	a.swing.why = "x"
	expect.eq(s:apply(a).ok, true, "taken")
	local kept = s.togo.acts.A
	expect.eq(kept.input, nil, "an unknown input is not kept")
	expect.eq(kept.plan.evil, nil, "nor a junk plan field")
	expect.eq(kept.launch.note, nil, "nor a junk launch field")
	expect.eq(kept.extra, nil, "nor a junk field")
	expect.eq(json.encode(kept.plan), json.encode(clean.togo.acts.A.plan), "the plan the honest baton keeps")
	local snap = s:snapshot()
	local ok, err = pcall(session.restore, snap, nil, { names = "check" })
	expect.truthy(ok, "a strict restore takes it: " .. tostring(err))
	-- the honest baton's stored form is exactly what it was before 1.4.2: every field kept
	local want = {}
	for _, k in ipairs { "type", "side", "round", "how", "launch", "stance", "target", "swing", "verdicts",
		"plan", "input", "scripted", "at" } do want[k] = honest[k] end
	expect.eq(json.encode(clean.togo.acts.A), json.encode(want), "the honest baton kept whole")
end)

test("hostile: a baton to go with an absurd launch is refused, the match as it was", function()
	local s = togoMatch()
	local honest = honestTogo(s, "A")
	local hash = s:hash()
	for _, b in ipairs { { "launch.speed", 1e300 }, { "launch.loft", 0 / 0 }, { "stance.x", 1e9 }, { "swing.back", "x" } } do
		local a = copy(honest)
		set(a, b[1], b[2])
		local r = s:apply(a)
		expect.eq(r.ok, false, "refused: " .. b[1])
		expect.eq(s:hash(), hash, "the match as it was")
	end
	expect.eq(s:apply(copy(honest)).ok, true, "the honest baton still goes in")
end)

-- ---------- the score sheet's headers ----------

test("hostile: a restored match's surface or mode cannot add a header", function()
	local s = newMatch()
	s:apply(honestThrow(s))
	local d = json.decode(s:snapshot())
	d.save.game.surface = 'Grass"]\n[Win "Team B'
	d.save.mode = 'x"] [Win "Team B'
	local r = session.restore(json.encode(d))
	local text = r:sheet().text
	local wins, lines = 0, 0
	for line in text:gmatch("[^\n]+") do
		if line:match("^%[Win ") then wins = wins + 1 end
		if line:match("^%[") then
			lines = lines + 1
			expect.truthy(line:match('^%[[^%]"]+ "[^"%]%[]*"%]$'), "one header a line: " .. line)
		end
	end
	expect.eq(wins, 0, "no Win header in a match not over")
	expect.truthy(lines > 5, "the headers are there")
	-- what the engine writes is written as it always was
	expect.eq(tw.notation.cleanName("U.S. Championship 4.0, 2-4-6"), "U.S. Championship 4.0, 2-4-6", "Rules")
	expect.eq(tw.notation.cleanName("throw to go: Team A 0.42 m, Team B king down; 2 rounds"),
		"throw to go: Team A 0.42 m, Team B king down; 2 rounds", "the throw to go's line")
end)

-- ---------- a replay's log ----------

local function cpuLog(seed)
	local setup = { mode = "match", seed = seed, cpu = "both", start = START, maxTurns = 6 }
	local s = session.new(copy(setup))
	local h0 = s:hash()
	s:setControl { sides = {}, cpu = true }
	local out = s:cpuPlay {}
	local log = {}
	for i, st in ipairs(out.steps) do log[i] = { a = st.a, h = st.h } end
	return setup, h0, log
end

test("hostile: a replay's log longer than any host keeps is refused before anything is set out", function()
	local setup, h0, log = cpuLog(4)
	local long = {}
	for i = 1, replay.MAX_ACTIONS + 1 do long[i] = log[(i - 1) % #log + 1] end
	local ok, err = pcall(replay.new, { setup = setup, h0 = h0, log = long })
	expect.eq(ok, false, "refused")
	expect.truthy(tostring(err):find("at most", 1, true), "why: " .. tostring(err))
	local r = call("replayLoad", { setup = setup, h0 = h0, log = long })
	expect.truthy(r.error, "kubbCall refuses it")
	-- the honest log plays as before
	local rp = replay.new { setup = setup, h0 = h0, log = log }
	local info = rp:finish()
	expect.eq(info.differs, false, "the honest replay agrees")
	expect.eq(info.done, true, "done")
end)

test("hostile: a replay stops at the turn past MAX_TURNS", function()
	local setup, h0, log = cpuLog(4)
	local keep = replay.MAX_TURNS
	replay.MAX_TURNS = 2
	local ok, err = pcall(function()
		local rp = replay.new { setup = setup, h0 = h0, log = log }
		local info = rp:finish()
		expect.eq(info.done, true, "it stops")
		expect.truthy(info.i < #log, "before the log's end")
		expect.eq(info.differs, true, "and says so")
		expect.eq(info.refusedAt, info.i, "at the next action")
		expect.eq(rp:turn(), 3, "on the turn past the cap")
	end)
	replay.MAX_TURNS = keep
	assert(ok, err)
end)

-- ---------- the api: a new that fails keeps a replay read only ----------

test("hostile: a new that fails leaves a loaded replay read only", function()
	local setup, h0, log = cpuLog(4)
	expect.truthy(not call("replayLoad", { setup = setup, h0 = h0, log = log }).error, "loaded")
	local bad = call("new", { mode = "match", seed = 1, teams = { A = { players = { { name = "Ann", throw = "wild" } } } } })
	expect.truthy(bad.error, "the new fails")
	local r = call("apply", { type = "resign" })
	expect.truthy(r.error and r.error:find("read only", 1, true), "still read only: " .. tostring(r.error))
	call("replayEnd", {})
end)

-- ---------- generated names: no roll at all ----------

test("hostile: a computer player's name when no roll makes one is the seat's default", function()
	local namegen = tw.namegen
	local roll = namegen.roll
	namegen.roll = function() return nil end
	local ok, s = pcall(session.new, { mode = "match", seed = 2,
		teams = { A = { name = "Team A" }, B = { name = "Team B", players = { { name = "Bo" }, { cpu = true } } } } })
	namegen.roll = roll
	expect.truthy(ok, "the match is made: " .. tostring(s))
	expect.eq(s.m.game.teams.B.players[2].name, "Player 2", "the default")
end)

-- ---------- another player's aim (4.0.7) ----------

test("hostile: an aim this engine could not draw is ignored; the frame and view still answer", function()
	call("new", { mode = "match", seed = 7, start = START, teams = { A = { name = "Team A" }, B = { name = "Team B" } } })
	local good = call("aimState", {})
	local h0 = call("hash", {}).hash
	local view0 = kubbCall("view", "")
	for _, bad in ipairs({ "{}", "[1,2,3]", '{"x":"a","y":1}', '{"x":1}', '{"x":1,"y":1e999}',
		'{"x":1,"y":2,"tilt":"left"}', '{"x":1,"y":2,"spin":[]}', '{"x":1,"y":2,"phase":5}', '{"x":1,"y":2,"on":{}}',
		'{"x":1,"y":2,"tx":-1e999}' }) do
		local r = kubbCall("showAim", bad)
		expect.truthy(not r:find('"error"'), "answered: " .. bad .. " -> " .. r:sub(1, 120))
		expect.eq(kubbCall("view", ""), view0, "the view as it was after " .. bad)
		expect.truthy(not kubbCall("frame", '{"now":1}'):find('"error"'), "a frame after " .. bad)
		expect.eq(call("hash", {}).hash, h0, "the hash as it was after " .. bad)
	end
	-- a whole aim still shows
	local r = call("showAim", good)
	expect.truthy(r.aim ~= nil and r.camera ~= nil, "a whole aim is drawn")
end)

test("hostile: every aim a match writes is one showAim draws", function()
	local s = newMatch({ cpu = "both", teams = { A = { name = "Team A", players = { { name = "Team A", level = "club", cpu = true } } },
		B = { name = "Team B", players = { { name = "Team B", level = "pro", cpu = true } } } } })
	local n, drawn = 0, 0
	for _ = 1, 600 do
		if s.phase == "over" then break end
		if s.phase == "throw" then
			n = n + 1
			if session.Session.aimDrawable(json.decode(json.encode(s:aimState()))) then drawn = drawn + 1 end
		end
		local ok, a = pcall(s.cpuAction, s)
		if not ok or not a then break end
		expect.truthy(s:apply(json.decode(json.encode(a))).ok, "the computer's action")
	end
	expect.truthy(n > 20, "aims seen: " .. n)
	expect.eq(drawn, n, "every aim drawable")
end)

test("hostile: a launch whose landing cannot be predicted still answers in JSON", function()
	call("new", { mode = "match", seed = 3, start = START, cpu = "both",
		teams = { A = { players = { { level = "club", cpu = true } } }, B = { players = { { level = "club", cpu = true } } } } })
	local start = kubbCall("snapshot", "")
	local a = call("cpuPlay", {}).steps[1].a
	for _, sp in ipairs({ -3500, -4476, -9999 }) do
		kubbCall("restore", start)
		local x = json.decode(json.encode(a))
		x.launch.speed = sp
		local out = kubbCall("apply", json.encode(x))
		local r = json.decode(out)
		expect.eq(r.error, nil, "no error at speed " .. sp .. ": " .. out:sub(1, 120))
		expect.eq(r.ok, true, "taken, as it was before (a bound on speed is a rule)")
		expect.eq(r.recording.landing, nil, "no landing to draw")
		expect.truthy(not kubbCall("hash", ""):find('"error"'), "the hash answers")
	end
end)

test("hostile: a throw whose how is not the one set up is refused, the match as it was", function()
	call("new", { mode = "match", seed = 3, start = START, cpu = "both",
		teams = { A = { players = { { level = "club", cpu = true } } }, B = { players = { { level = "club", cpu = true } } } } })
	local start = kubbCall("snapshot", "")
	local a = call("cpuPlay", {}).steps[1].a
	expect.eq(a.how, "baton", "the first throw is a baton")
	for _, how in ipairs({ "Z", "kubb", "drill", 5, json.null }) do
		kubbCall("restore", start)
		local h0 = call("hash", {}).hash
		local x = json.decode(json.encode(a))
		x.how = how
		local r = call("apply", x)
		expect.eq(r.ok, false, "refused: " .. tostring(how))
		expect.eq(call("hash", {}).hash, h0, "the match as it was")
	end
	kubbCall("restore", start)
	expect.eq(call("apply", a).ok, true, "the honest throw is taken")
end)

test("hostile: a kubb's throw is a lob or a drill; a baton's how on it is refused", function()
	call("new", { mode = "match", seed = 3, start = START, cpu = "both",
		teams = { A = { players = { { level = "club", cpu = true } } }, B = { players = { { level = "club", cpu = true } } } } })
	local steps = call("cpuPlay", {}).steps
	-- the first kubb thrown: replay up to it, then try it with other hows
	local start = call("new", { mode = "match", seed = 3, start = START, cpu = "both",
		teams = { A = { players = { { level = "club", cpu = true } } }, B = { players = { { level = "club", cpu = true } } } } })
	local k
	for i, st in ipairs(steps) do
		if st.a.type == "throw" and (st.a.how == "lob" or st.a.how == "drill") then k = i break end
		expect.eq(call("apply", st.a).ok ~= false, true, "step " .. i)
	end
	expect.truthy(k, "a kubb is thrown")
	local before = kubbCall("snapshot", "")
	local h0 = call("hash", {}).hash
	for _, how in ipairs({ "baton", "kubb", "Z" }) do
		kubbCall("restore", before)
		local x = json.decode(json.encode(steps[k].a))
		x.how = how
		expect.eq(call("apply", x).ok, false, "refused: " .. how)
		expect.eq(call("hash", {}).hash, h0, "the match as it was")
	end
	kubbCall("restore", before)
	expect.eq(call("apply", steps[k].a).ok, true, "the honest kubb (" .. steps[k].a.how .. ") is taken")
	expect.eq(call("hash", {}).hash, steps[k].h, "and lands as it did")
end)

-- (4.1.2) A person's throw carries `input` ("pointer" or "touch"), kept on its recording. A list
-- with a gap in it cannot be written as JSON: the throw was applied and the call then failed,
-- which left the match one throw past the client that asked.
test("a throw's input that is not text is left out, and the throw counts as it would", function()
	local ANN, BO = "memberAnn01", "memberBo002"
	local OPTS = { mode = "match", seed = 21, start = { year = 2026, month = 12, day = 24, hour = 12, min = 0 },
		teams = { A = { name = "Oak", players = { { name = "Ash", key = ANN } } },
			B = { name = "Elm", players = { { name = "Rowan", key = BO } } } } }
	-- Ann's throw, made on the dial
	local X = session.new(json.decode(json.encode(OPTS)))
	local sol = X.ts.sol
	local back, a, act = (sol.powerLo + sol.powerHi) / 2, 0, nil
	while a > -back and not act do a = math.max(-back, a - 6); act = X:frame({ dt = 1 / 60, arm = a }).action end
	for _ = 1, 60 do
		if act then break end
		a = math.min(sol.release, a + 40)
		act = X:frame({ dt = 1 / 60, arm = a }).action
	end
	expect.truthy(act, "a throw")
	expect.eq(act.input, "pointer")
	local text = json.encode(act)
	for _, bad in ipairs { '[1,null,2]', '[null,1]', '[]', '{"a":1}', '5', 'true', 'null' } do
		local sent = text:gsub('"input":"pointer"', function() return '"input":' .. bad end)
		expect.truthy(sent ~= text)
		call("new", json.encode(OPTS))
		local r = call("applyFrom", '{"a":' .. sent .. ',"from":"' .. ANN .. '","ctx":{"host":"' .. BO .. '"},"check":true}')
		expect.eq(r.error, nil, bad)
		expect.truthy(r.ok, bad .. ": " .. tostring(r.why))
		expect.eq(r.recording.input, nil, bad)
		expect.eq(call("hash", "{}").hash, X:hash(), bad)
	end
	call("new", json.encode(OPTS))
	expect.eq(call("apply", text).recording.input, "pointer")
end)
