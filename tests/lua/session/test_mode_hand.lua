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

test("a mode's watched turn, fast action and replay agree for each hand", function()
	for _, v in ipairs { "power", "baseball" } do
		for level, meter in pairs { beginner="easy", club="standard", pro="hard" } do
			local s = match(v, 1, level)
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
			expect.eq(tw.match.togoSetup(s.m, "A").pressHand, "level")
		end
	end
	local k = match(nil, 1, "beginner")
	k:cpuAction()
	expect.eq(k.ts.cpuAim.clock, nil)
	expect.eq(tw.match.togoSetup(k.m, "A").pressHand, nil)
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
