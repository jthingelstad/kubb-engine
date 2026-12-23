-- Time and launch come from the same seeded stroke, including on replay.
import "session/api"
import "tests/lua/session/helpers"
local S, J = tw.web.session, tw.web.json
S.useTune("pointer")
local function match(variant, seed, level)
	local function team(name)
		return { name = name, players = { { name = name, level = level } } }
	end
	return S.new { mode="match", cpu="both", variant=variant, seed=seed, raising="auto",
		start={year=2026,month=12,day=23,hour=8,min=0}, scene=variant=="speed" and "speedway" or nil,
		teams={A=team("Alex"),B=team("Sam")} }
end

test("Kubb and modes: a watched turn, fast action and replay agree for each hand", function()
	for _, v in ipairs { false, "power", "baseball" } do
		for level, meter in pairs { beginner="easy", club="standard", pro="hard" } do
			local s = match(v or nil, 1, level)
			while s.phase == "variant" do assert(s:apply(s:cpuAction()).ok) end
			local snap = s:snapshot()
			local fast, peer = S.restore(snap), S.restore(snap)
			local action = fast:cpuAction()
			expect.eq(fast.ts.cpuAim.clock.meter, meter)
			local watched
			for _ = 1, 150 do
				watched = s:frame { dt=0.08, speed=8 }.action
				if watched then break end
			end
			expect.eq(J.encode(watched), J.encode(action))
			expect.truthy(tw.web.check.throw(peer, action).ok)
			expect.truthy(peer:apply(action).ok)
			expect.eq(peer:hash(), s:hash())
			local opening = tw.match.togoSetup(s.m, "A")
			local toss = tw.togo.cpuThrow(opening, tw.autothrow.rng(82), level, 1)
			expect.eq(toss.clock.meter, meter)
		end
	end
end)

test("Kubb repeats both presses and the let-down from the same saved aim", function()
	-- Seed 137 stops below zero on the first attempt. Only the second spends a baton.
	local s = match(nil, 137, "beginner")
	local other = S.restore(s:snapshot())
	local action = s:cpuAction()
	local clock = s.ts.cpuAim.clock
	expect.eq(#clock.attempts, 2)
	local first, last = clock.attempts[1], clock.attempts[2]
	expect.truthy(first.stop < 0)
	expect.near(last.at, first.finish + 0.5)
	expect.near(last.power, last.back / clock.descent)
	expect.near(last.finish, last.at + last.power + (last.back + last.stop) / clock.sweep)
	expect.eq(clock.seconds, last.finish)
	expect.eq(J.encode(other:cpuAction()), J.encode(action))
	expect.eq(J.encode(other.ts.cpuAim.clock), J.encode(clock))
	expect.truthy(other:apply(action).ok)
	expect.truthy(s:apply(action).ok)
	expect.eq(other:hash(), s:hash())
end)

test("both races use Standard and pay for the entire stroke after thinking", function()
	for _, level in ipairs { "beginner", "club", "pro" } do
		for _, r in ipairs { match("speed", 1, level), manyRace(manyBots(2, level), 4) } do
			local a = r:cpuNext("A")
			local clock = r.lanes.A.ts.cpuAim.clock
			expect.eq(clock.meter, "standard")
			local rng = tw.autothrow.rng(S.mix(r.seed, tw.speedRace.PACE_PURPOSE, 4096))
			local u = (rng.next() + rng.next()) / 2
			local think = r.game.pace(level).think
			expect.eq(a.t, math.floor(think[1] + (think[2]-think[1])*u + clock.seconds*1000))
			expect.truthy(r:raceCheck(a).ok)
			a.t = a.t - 1
			expect.eq(r:raceCheck(a).ok, false)
		end
	end
end)
