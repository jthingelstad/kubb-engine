-- Kubb 99 (modes/speed/many.lua) on a shared pitch: two people and two computers throwing at
-- once on two clients, replayed and checked; and a person with seven computers named by
-- botnames. The rules are in test_mode_speed_many; apart, so each file keeps to CI's budget.
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local session, json, trust = tw.web.session, tw.web.json, tw.web.trust
local START = { year = 2026, month = 12, day = 21, hour = 12, min = 0 }
local MANY = tw.speedMany
local many = manyRace -- helpers.lua

test("two people and two computers share a pitch, throwing at once, and it replays", function()
	local players = { { name = "Alex", key = "m1" }, { name = "Sam", key = "m2" },
		{ name = "Beginner Bot", level = "beginner", cpu = true }, { name = "Club Bot", level = "club", cpu = true } }
	local a = many(players, 11)
	local start = a:snapshot()
	local b = session.restore(start, nil, { strict = true })
	a:setControl { lanes = { "A", "C", "D" }, cpu = true, me = "m1" }
	b:setControl { lanes = { "B" }, cpu = false, me = "m2" }
	expect.eq(a.mine, "A")
	expect.eq(b.mine, "B")
	local ctx = { host = "m1", teams = { A = { "m1" }, B = { "m2" } }, connected = { "m1", "m2" } }
	local clients = { { s = a, id = "m1", L = "A", n = 0 }, { s = b, id = "m2", L = "B", n = 0 } }
	local function armsFor(s, short)
		local sol = s.ts.sol
		local back = (sol.powerLo + sol.powerHi) / 2 * (short and 0.7 or 1)
		local arms = { 0, -5 }
		local function sweep(from, to, dps)
			local step = (to > from and 1 or -1) * dps / 60
			local x = from
			while x ~= to do
				x = x + step
				if (step > 0 and x > to) or (step < 0 and x < to) then x = to end
				arms[#arms + 1] = x
			end
		end
		sweep(-5, -back, 400)
		sweep(-back, sol.release, 2400)
		for _ = 1, 8 do arms[#arms + 1] = sol.release end
		return arms
	end
	local log, carried = {}, 0
	local frame = 0
	while a.race.phase ~= "over" and frame < 60 * 600 do
		frame = frame + 1
		local now = math.floor(frame * 1000 / 60)
		for k, c in ipairs(clients) do
			local o = clients[3 - k]
			local need = c.s:need()
			local arm
			if need.kind == "throw" and now >= c.s.race.rec[c.L].known then
				if not c.arms then c.n = c.n + 1; c.arms, c.at = armsFor(c.s, c.n % 3 == 2), 1 end
				arm = c.arms[c.at]
				c.at = math.min(c.at + 1, #c.arms)
			end
			local out = c.s:frame { dt = 1 / 60, now = now, arm = arm }
			for _, act in ipairs(out.actions) do
				if act.type == "throw" and act.lane == c.L then
					c.arms = nil
					expect.truthy(act.got ~= nil, "a person's throw carries got")
					if act.to then carried = carried + 1 end
				end
				act = json.decode(json.encode(act))
				local t = trust.apply(o.s, act, { from = c.id, ctx = ctx, check = true })
				expect.truthy(t.ok, "the other client takes it: " .. tostring(t.why))
				log[#log + 1] = { a = act, from = c.id }
			end
		end
		expect.eq(a:hash(), b:hash())
		if a:hash() ~= b:hash() then break end
	end
	expect.eq(a.race.phase, "over")
	expect.truthy(carried > 0, "the people's throws name a rival")
	local r = tw.web.replay.new { start = start, log = log, checkCpu = true, checkThrows = true }
	local info = r:finish()
	expect.truthy(info.over and not info.differs and not info.forged and not info.outOfBounds, "the replay agrees")
	expect.eq(r.s:hash(), a:hash())
	expect.eq(MANY.gotProblem(r.s), nil)
	local f = tw.web.badgefacts.ofMode { start = start, log = log, snap = a:snapshot(), verify = true }
	expect.truthy(f.ok, tostring(f.why or f.step))
	expect.eq(f.winner, a.race.winner)
end)

test("a person and seven computers named by botnames: the names check takes them; facts say cpu", function()
	local B = tw.botnames
	local p = { { name = "Alex" } }
	for i = 1, 7 do p[#p + 1] = { name = B.name("beginner", i), level = "beginner", cpu = true } end
	expect.eq(p[8].name, "Beginner Bot 7")
	local r = session.new { mode = "match", variant = "speed", scene = "speedway", seed = 5, start = START,
		game = "many",
		teams = { A = { name = "Alex", players = { { name = "Alex" } } }, B = { name = p[2].name, players = { { name = p[2].name } } } },
		variantOptions = { players = p } }
	r:setControl { lanes = { "A" }, cpu = true }
	local start = r:snapshot()
	local log = {}
	for _, st in ipairs(r:cpuPlay { now = 1000 }.steps) do log[#log + 1] = { a = st.a, from = "host" } end
	local leave = { type = "variant", act = "leave", lane = "A", t = 1000 }
	expect.truthy(r:apply(leave).ok)
	log[#log + 1] = { a = leave, from = "host" }
	for _, st in ipairs(r:cpuPlay {}.steps) do log[#log + 1] = { a = st.a, from = "host" } end
	expect.eq(r.race.phase, "over")
	local f = tw.web.badgefacts.ofMode { start = start, log = log, snap = r:snapshot(), verify = true }
	expect.truthy(f.ok, tostring(f.why or f.step))
	expect.eq(f.seats.A.cpu, nil, "the person's lane")
	for _, L in ipairs(r.race.lanes) do
		if L ~= "A" then expect.eq(f.seats[L].cpu, true, L) end
	end
end)
