-- The offer is a short, straight shot. Pro chooses the more distant pair
-- at an angle instead. Watch the real turn in each thrower's view frame.
import "session/session"
tw.web.session.useTune("pointer")
local session, T, P, A = tw.web.session, tw.web.throw, tw.plan, tw.autothrow

local function field(side)
	local s = session.new { mode = "match", seed = 3, first = side, cpu = side, computer = "pro",
		raising = "auto", start = { year = 2026, month = 12, day = 2, hour = 10, min = 0 } }
	-- Supply earlier results in the thrower's frame, as in test_kingline.
	local function resolve(fell, x, y)
		local bodies = {}
		if x then
			local h = math.sqrt(0.5)
			bodies[s.setup.kubb] = { x = x, y = y, z = 0.04, qw = h, qx = h, qy = 0, qz = 0 }
		end
		tw.match.resolve(s.m, { toppled = fell or {}, kingToppled = false, touched = {}, bodies = bodies }, false)
		s:advance()
	end
	local function missRemaining()
		for _ = 1, 6 do
			if s.setup.kind == "toss" then return end
			resolve()
		end
		expect.eq(s.setup.kind, "toss")
	end
	local id = side == "A" and "b" or "a"
	resolve({ id.."1", id.."2", id.."3", id.."4" })
	missRemaining()
	resolve(nil, -1.25, 4.89)
	resolve(nil, -1, 4.7)
	resolve(nil, -1.1, 4.4)
	resolve(nil, -1.55, 4.65)
	resolve({ id.."2", id.."3", id.."4" })
	missRemaining()
	resolve(nil, 0.4, 4.15)
	resolve(nil, 1.32, 5)
	resolve(nil, 1.35, 5.12)
	return s
end

local function watch(side)
	local s = field(side)
	expect.eq(s.frameSide, side)
	local offer = s:aimView()
	expect.truthy(offer.watching and offer.advY and offer.plan.flatBaton)
	local fast = session.restore(s:snapshot()):cpuAction()
	local aim = s:frame { dt = 1 / 60 }.aim
	local cpu = s.cpuAim
	local p = cpu.plan
	expect.truthy(p.dist > offer.plan.dist and p.swivel ~= cpu.swivel)
	expect.eq(aim.marker.on, cpu.on)
	for _, k in ipairs { "dist", "release", "speed", "loft", "swivel", "back" } do
		expect.eq(aim.plan[k], p[k], k)
	end
	expect.eq(aim.plan.flatBaton, false)
	expect.eq(aim.thrower.swivel, p.swivel)
	-- A person choosing that same line and ARC sees the same clean flight.
	local player = T.new { surface = s.ts.surface, scene = s.ts.scene }
	T.prepare(player, s.setup)
	T.setTarget(player, p.tx, p.ty, false)
	T.setStance(player, cpu.x, cpu.y)
	T.setArc(player, p.release)
	expect.near(aim.controls.arc.value, p.release)
	expect.near(aim.controls.arc.min, T.controls(player).arc.min)
	for i, pt in ipairs(T.arcPoints(player)) do
		local guide = aim.arc[i]
		expect.near(guide.x, pt[1])
		expect.near(guide.y, pt[2])
		expect.near(guide.z, pt[3])
	end
	for _ = 1, 60 do
		local out = s:frame { dt = 0.1, speed = 8 }
		if out.action then
			expect.eq(tw.web.json.encode(out.action), tw.web.json.encode(fast))
			expect.near(out.action.launch.swivel, cpu.swivel)
			expect.eq(s.ts.mode, "aim")
			expect.eq(out.aim.marker.shown, false)
			expect.eq(out.aim.plan.dist, s.ts.sol.dist)
			expect.eq(out.aim.controls.arc.value, s.ts.sol.release)
			expect.eq(out.aim.arc, nil)
			local nextAim = s:frame { dt = 1 / 60 }.aim
			expect.eq(nextAim.marker.shown, true)
			expect.eq(nextAim.plan.dist, s.cpuAim.plan.dist)
			expect.eq(nextAim.marker.on, s.cpuAim.on)
			return
		end
		expect.eq(out.aim.plan.dist, p.dist)
	end
	error("computer did not release")
end

test("a watched shared-hand baton shows the chosen line until release", function()
	local flat, height, carry, shared = P.tune.flatHand, T.tune.fixedAimHeight, T.tune.carryArc, A.tune.sharedHand
	P.tune.flatHand, T.tune.fixedAimHeight, T.tune.carryArc, A.tune.sharedHand = 1, true, true, 1
	local ok, err = pcall(function()
		for _, side in ipairs { "A", "B" } do watch(side) end
	end)
	P.tune.flatHand, T.tune.fixedAimHeight, T.tune.carryArc, A.tune.sharedHand = flat, height, carry, shared
	if not ok then error(err, 0) end
end)
