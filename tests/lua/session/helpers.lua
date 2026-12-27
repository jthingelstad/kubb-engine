-- Helpers the session's match tests share (test_match, test_check, test_replay), loaded
-- with `import "tests/lua/session/helpers"` so each of those files also runs on its own
-- (CI runs the session's test files one process each). Globals, as before.
import "session/session"
import "session/json"
import "core/autothrow"

function matchTeams(na, nb)
	local A, B = { "Alex", "Kim", "Max", "Nell", "Otto", "Pia" }, { "Sam", "Lee", "Dana", "Rae", "Sol", "Tam" }
	local ta, tb = { name = "North", players = {} }, { name = "South", players = {} }
	for i = 1, na do ta.players[i] = { name = A[i] } end
	for i = 1, nb do tb.players[i] = { name = B[i] } end
	return { A = ta, B = tb }
end

-- Run frames until the computer's throw leaves; returns the frame's output.
function cpuThrow(s)
	for _ = 1, 600 do
		local o = s:frame { dt = 1 / 60 }
		if o.action then return o end
	end
	error("the computer did not throw")
end

-- A scripted human throw: the computer's choice for this set-up (its own rng,
-- scatter `scale`), thrown as a human action.
function scriptedAction(s, r, scale)
	local throw, json, autothrow = tw.web.throw, tw.web.json, tw.autothrow
	local ts = s.ts
	local a = autothrow.choose(s.setup, r, scale)
	throw.showAim(ts, a)
	local L, how = throw.cpuLaunch(ts, a)
	ts.playerX, ts.playerY = a.x, a.y
	return json.decode(json.encode(s:throwAction(L, how, { back = a.swing.back, stop = a.swing.releaseAngle,
		verdicts = L })))
end

-- Kubb 99 (modes/speed/many.lua): n computer players, and a race of the players given.
function manyBots(n, level)
	local out = {}
	for i = 1, n do out[i] = { name = "Bot " .. string.char(64 + i), level = level or "beginner", cpu = true } end
	return out
end

function manyRace(players, seed)
	return tw.web.session.new { mode = "match", variant = "speed", scene = "speedway", seed = seed or 3, start = { year = 2026, month = 12, day = 21, hour = 12, min = 0 },
		game = "many",
		teams = { A = { name = players[1].name, players = { { name = players[1].name } } },
			B = { name = players[2].name, players = { { name = players[2].name } } } },
		variantOptions = { players = players } }
end

-- ---------- a race on a server (test_mode_speed_served*.lua) ----------
local json = tw.web.json
local function wire(v) return json.decode(json.encode(v)) end

-- One game: `people` on their dials among `lanes`, each app's messages late[i] ms on the way (each way).
function servedGame(o)
	local p = manyBots(o.lanes)
	local ids = { "m1", "m2", "m3", "m4" }
	for i = 1, o.people do p[i] = { name = "P" .. i, key = ids[i] } end
	local s = manyRace(p, o.seed or 5)
	local start = s:snapshot()
	s:setControl { server = true }
	local G = { server = s, apps = {}, log = {}, refused = 0, own = 0, changed = 0, mine = 0, start = start }
	for i = 1, o.people do
		local r = tw.web.session.restore(start)
		r:setControl { served = true, me = ids[i] }
		G.apps[i] = { r = r, id = ids[i], late = o.late[i], inbox = {}, at = 1 }
	end
	-- somebody who only watches, and hears of everything late
	if o.watcher then
		local r = tw.web.session.restore(start)
		r:setControl { served = true, me = "w" }
		G.apps[#G.apps + 1] = { r = r, id = "w", late = 300, inbox = {}, at = 1 }
	end
	local up, seq = {}, 0
	local ctx = { host = "server" }
	local function tell(now, acts)
		for _, x in ipairs(acts) do
			G.log[#G.log + 1] = wire(x.a)
			for _, A in ipairs(G.apps) do A.inbox[#A.inbox + 1] = { at = now + A.late, m = wire(x) } end
		end
	end
	local function swing(r)
		local sol = r.ts.sol
		local back, list = (sol.powerLo + sol.powerHi) / 2, { 0, -5 }
		for x = -5 - 400 / 60, -back, -400 / 60 do list[#list + 1] = x end
		list[#list + 1] = -back
		for x = -back + 40, sol.release, 40 do list[#list + 1] = x end
		for _ = 1, 8 do list[#list + 1] = sol.release end
		return list
	end
	for frame = 1, 60 * 615 do
		local now = math.floor(frame * 1000 / 60)
		-- the server: what has arrived, then what is due
		table.sort(up, function(x, y) if x.at ~= y.at then return x.at < y.at end return x.seq < y.seq end)
		while up[1] and up[1].at <= now do
			local e = table.remove(up, 1)
			local r = s:serveAct { a = e.a, from = e.A.id, ctx = ctx, now = now }
			tell(now, r.acts)
			G.next = r.next or math.huge
			if not r.ok then
				G.refused, G.why = G.refused + 1, r.why
				if r.state then e.A.inbox[#e.A.inbox + 1] = { at = now + e.A.late, m = { lane = r.lane, state = r.state, reset = true } } end
			end
		end
		if not G.next or now >= G.next then
			local r = s:serve { now = now }
			G.next = r.next or math.huge
			tell(now, r.acts)
		end
		if o.gone and now >= o.gone.at and not G.left then
			G.left = s:serveGone { lane = o.gone.lane, now = now }
			tell(now, G.left.acts)
			G.next = G.left.next or math.huge
		end
		local busy = false
		for _, A in ipairs(G.apps) do
			-- its connection dropped: it is given the match as the server has it
			if o.back and A.id == o.back.id and now >= o.back.at and not G.came then
				G.came = true
				A.r = tw.web.session.restore(s:snapshot())
				A.r:setControl { served = true, me = A.id }
				A.inbox, A.arms = {}, nil
				for i = #up, 1, -1 do if up[i].A == A then table.remove(up, i) end end
			end
			local r = A.r
			-- a throw worked out over several frames: what comes meanwhile waits
			if A.later and frame >= A.done then A.later(); A.later = nil end
			while A.inbox[1] and A.inbox[1].at <= now do
				local m = table.remove(A.inbox, 1).m
				local t = r:take(m)
				expect.truthy(t.ok, tostring(t.why))
				if t.held then G.held = (G.held or 0) + 1 end
				if m.lane == r.mine and m.a then
					G.mine = G.mine + 1
					if t.changed then G.changed = G.changed + 1 end
				end
				if m.reset then A.arms = nil end
			end
			local arm
			if r.mine and r:need().kind == "throw" and now >= r.race.rec[r.mine].known and not (o.idle and o.idle(A, now)) then
				if not A.arms then A.arms, A.at = swing(r), 1 end
				arm, A.at = A.arms[A.at], math.min(A.at + 1, #A.arms)
			end
			local out = r:frame { dt = 1 / 60, now = now, arm = arm, slice = o.slice and { steps = 100 } or nil }
			if out.later then A.later, A.done = out.later, frame + 30 end
			for _, a in ipairs(out.actions) do
				expect.eq(a.lane, r.mine)
				expect.eq(a.type, "throw", "an app sends its own throws alone")
				A.arms, G.own, seq = nil, G.own + 1, seq + 1
				up[#up + 1] = { at = now + A.late, a = wire(a), A = A, seq = seq }
			end
			busy = busy or #A.inbox > 0 or A.later ~= nil
		end
		if s.race.phase == "over" and not busy and #up == 0 then break end
	end
	return G
end

function servedAgree(G)
	expect.eq(G.server.race.phase, "over")
	for _, A in ipairs(G.apps) do
		expect.eq(A.r.race.phase, "over")
		for _, L in ipairs(G.server.race.lanes) do expect.eq(A.r:laneText(L), G.server:laneText(L)) end
		expect.eq(A.r:snapshot(), G.server:snapshot())
	end
	-- the game the server kept is one its log makes again
	local x = tw.web.session.restore(G.start)
	for i, a in ipairs(G.log) do
		local r = x:apply(a)
		expect.truthy(r.ok, i .. ": " .. tostring(r.why))
	end
	expect.eq(x:hash(), G.server:hash())
end
