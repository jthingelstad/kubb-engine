-- Races with any number of lanes and cross events (docs/notes/races.md "Cross events"):
-- four lanes, and a game made for this test where each baseline kubb you knock down stands
-- back up on the next lane's baseline 1.5 s later (the hall of many pitches, in small).
-- Every order of the log, each lane in its own order, ends in one hash, also when a lane's
-- actions come late and its events land in another lane's past.
import "session/api"
tw.web.session.useTune("pointer")
local session, json, race = tw.web.session, tw.web.json, tw.speedRace
local START = { year = 2026, month = 12, day = 21, hour = 12, min = 0 }

local KR = tw.modes.get("speed").kingrace
local Relay = {}
for k, v in pairs(KR) do Relay[k] = v end
Relay.delivered = 0

local function nextLane(r, L)
	local ls = r.race.lanes
	for i, x in ipairs(ls) do if x == L then return ls[i % #ls + 1] end end
end

function Relay.cross(r, L, a, res)
	local out = {}
	for _, e in ipairs(res.events or {}) do
		-- the first two kubbs a lane knocks down cross (so a race of four stays short)
		if e.kind == "base" and r.race.rec[L].batons <= 6 then
			out[#out + 1] = { to = nextLane(r, L), at = a.t + 1500, kind = "stand", n = 1 }
		end
	end
	return out
end

-- Stand that many of the lane's knocked-down base kubbs back up where they stood (the lane's
-- match only: the race sets its throw up again).
function Relay.deliver(r, s, e)
	local g = s.m.game
	for _ = 1, e.n do
		local id = g.hand.B[1]
		if not id or g.phase == "over" then break end
		table.remove(g.hand.B, 1)
		local k = g.kubbs[id]
		k.where = "pitch"
		k.pose = { x = k.pose.x, y = k.pose.y, standing = true, angle = 0 }
		Relay.delivered = Relay.delivered + 1
	end
	local rec = r.race.rec[e.to]
	rec.down, rec.open = Relay.progress(s), Relay.open(s)
end

local function newRace(seed, game)
	local players = {
		{ name = "Alex", level = "pro", cpu = true }, { name = "Sam", level = "pro", cpu = true },
		{ name = "Kim", level = "pro", cpu = true }, { name = "Lee", level = "pro", cpu = true },
	}
	return race.new(game or Relay, { mode = "match", variant = "speed", scene = "speedway", seed = seed, start = START,
		teams = { A = { name = "Alex", players = { { name = "Alex" } } }, B = { name = "Sam", players = { { name = "Sam" } } } },
		variantOptions = { players = players } })
end

test("four lanes with cross events: one hash in every order of the log", function()
	local r = newRace(3)
	expect.eq(#r.race.lanes, 4)
	local start = r:snapshot()
	local log = {}
	for _, st in ipairs(r:cpuPlay {}.steps) do log[#log + 1] = st.a end
	expect.eq(r.race.phase, "over")
	expect.truthy(Relay.delivered > 0, "kubbs crossed between lanes")
	local want = r:hash()

	local by = {}
	for _, a in ipairs(log) do
		local L = a.lane or "close"
		by[L] = by[L] or {}
		by[L][#by[L] + 1] = a
	end
	local function play(order)
		-- restored as this test's game (a race restores only as the game that wrote it)
		local x = race.restore(Relay, json.decode(start), nil, {})
		for _, a in ipairs(order) do
			local res = x:apply(a)
			expect.truthy(res.ok, "taken: " .. tostring(res.why))
		end
		return x
	end
	-- neighbours swapped: every second pair of actions of two lanes in the other order
	local rr = {}
	for i, a in ipairs(log) do rr[i] = a end
	for i = 1, #rr - 1, 2 do
		local x, y = rr[i], rr[i + 1]
		if x.lane and y.lane and x.lane ~= y.lane then rr[i], rr[i + 1] = y, x end
	end
	expect.eq(play(rr):hash(), want)
	-- lane A's actions each come three places late: its kubbs land in lane B's past, and the
	-- race is played again from its lanes' starts
	local late, held = {}, {}
	for _, a in ipairs(log) do
		if a.lane == "A" then held[#held + 1] = { a = a, due = #late + 3 } else late[#late + 1] = a end
		while held[1] and #late >= held[1].due do late[#late + 1] = table.remove(held, 1).a end
	end
	for _, h in ipairs(held) do late[#late + 1] = h.a end
	-- a close (the host's) stays last
	for i, a in ipairs(late) do
		if a.act == "close" then table.remove(late, i); late[#late + 1] = a; break end
	end
	local x = play(late)
	expect.eq(x:hash(), want)
	expect.eq(x.race.winner, r.race.winner)
end)

test("a race of four is ranked, and its snapshot restores", function()
	local r = newRace(4, KR)
	r:cpuPlay {}
	expect.eq(r.race.phase, "over")
	expect.eq(#r.race.order, 4)
	local back = session.restore(r:snapshot(), nil, { strict = true })
	expect.eq(back:hash(), r:hash())
	expect.eq(#r:need().lines, 4)
end)
