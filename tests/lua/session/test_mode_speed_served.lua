-- A race on a server (4.2.0, modes/speed/served.lua): the server's session plays the game, and every
-- app plays its own lane and is told the rest, over a connection that takes its time.
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local session, json = tw.web.session, tw.web.json
local bots, many = manyBots, manyRace -- helpers.lua

local function wire(v) return json.decode(json.encode(v)) end

-- One game: `people` on their dials among `lanes`, each app's messages late[i] ms on the way (each way).
local function game(o)
	local p = bots(o.lanes)
	local ids = { "m1", "m2", "m3", "m4" }
	for i = 1, o.people do p[i] = { name = "P" .. i, key = ids[i] } end
	local s = many(p, o.seed or 5)
	local start = s:snapshot()
	s:setControl { server = true }
	local G = { server = s, apps = {}, log = {}, refused = 0, own = 0, changed = 0, mine = 0, start = start }
	for i = 1, o.people do
		local r = session.restore(start)
		r:setControl { served = true, me = ids[i] }
		G.apps[i] = { r = r, id = ids[i], late = o.late[i], inbox = {}, at = 1 }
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
			if not r.ok then
				G.refused, G.why = G.refused + 1, r.why
				if r.state then e.A.inbox[#e.A.inbox + 1] = { at = now + e.A.late, m = { lane = r.lane, state = r.state, reset = true } } end
			end
		end
		if not G.next or now >= G.next or o.always then
			local r = s:serve { now = now }
			tell(now, r.acts)
		end
		local busy = false
		for _, A in ipairs(G.apps) do
			local r = A.r
			while A.inbox[1] and A.inbox[1].at <= now do
				local m = table.remove(A.inbox, 1).m
				local t = r:take(m)
				expect.truthy(t.ok, tostring(t.why))
				if m.lane == r.mine and m.a then
					G.mine = G.mine + 1
					if t.changed then G.changed = G.changed + 1 end
				end
				if m.reset then A.arms = nil end
			end
			local arm
			if r:need().kind == "throw" and now >= r.race.rec[r.mine].known and not (o.idle and o.idle(A, now)) then
				if not A.arms then A.arms, A.at = swing(r), 1 end
				arm, A.at = A.arms[A.at], math.min(A.at + 1, #A.arms)
			end
			for _, a in ipairs(r:frame { dt = 1 / 60, now = now, arm = arm }.actions) do
				expect.eq(a.lane, r.mine)
				expect.eq(a.type, "throw", "an app sends its own throws alone")
				A.arms, G.own, seq = nil, G.own + 1, seq + 1
				up[#up + 1] = { at = now + A.late, a = wire(a), A = A, seq = seq }
			end
			busy = busy or #A.inbox > 0
		end
		if s.race.phase == "over" and not busy and #up == 0 then break end
	end
	return G
end

local function agree(G)
	expect.eq(G.server.race.phase, "over")
	for _, A in ipairs(G.apps) do
		expect.eq(A.r.race.phase, "over")
		for _, L in ipairs(G.server.race.lanes) do expect.eq(A.r:laneText(L), G.server:laneText(L)) end
		expect.eq(A.r:snapshot(), G.server:snapshot())
	end
	-- the game the server kept is one its log makes again
	local x = session.restore(G.start)
	for i, a in ipairs(G.log) do
		local r = x:apply(a)
		expect.truthy(r.ok, i .. ": " .. tostring(r.why))
	end
	expect.eq(x:hash(), G.server:hash())
end

test("eight lanes, three phones on slow connections: every phone ends with the server's game", function()
	local G = game { lanes = 8, people = 3, late = { 40, 150, 400 } }
	print(("own %d, refused %d (%s), mine %d, changed %d, log %d"):format(G.own, G.refused, tostring(G.why), G.mine, G.changed, #G.log))
	agree(G)
	expect.truthy(G.own > 20)
	expect.eq(G.refused, 0)
end)

test("a phone that never throws is put out by the server", function()
	local G = game { lanes = 2, people = 2, late = { 60, 60 }, idle = function(A) return A.id == "m2" end }
	print(G.own, G.refused, G.changed, G.server.race.how)
	agree(G)
end)
