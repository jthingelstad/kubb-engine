-- Isolate the angular step. Compare at the same time in the air, before
-- different corners can meet the ground and lead to different bounces.
import "session/api"
tw.web.session.useTune("pointer")
local W, B = tw.world, tw.body
local spins = {-69, -47, -25, -8.5, -3, 0, 3, 8.5, 25, 47, 69}

local function trial(name, run)
	test("airborne drill: " .. name, function()
		local t = W.tune
		local split, lone, islands, free = t.airSplit, W.loneFlight, t.islands, B.freeTurn
		local rounded, inertia, weights = B.tune.rounded, B.tune.profileInertia, B.tune.realWeights
		B.tune.rounded, B.tune.profileInertia, B.tune.realWeights = 1, 1, 0
		t.islands = 0 -- compare the full and lone paths at identical step sizes
		local ok, err = pcall(run)
		t.airSplit, W.loneFlight, t.islands, B.freeTurn = split, lone, islands, free
		B.tune.rounded, B.tune.profileInertia, B.tune.realWeights = rounded, inertia, weights
		if not ok then error(err, 0) end
	end)
end

local function flight(spin, parts, lone, side)
	W.tune.airSplit, W.loneFlight = parts, lone
	local w = W.new{surface="grass", scene="day", stakes=false, fixtures=false,
		side=side or "A", windX=side=="B" and -0.7 or 0}
	local loft, nose, heading, wobble = 90, 90, 0, 0
	if side == "A" then loft, nose, heading = 47, 43, 0.31 end
	if side == "B" then loft, nose, heading, wobble = 57, 33, -0.31, 1.5 end
	local b = W.launchDrill(w, "k", 0, 0, heading, loft, 7, nose, 0, spin, wobble, 0)
	for _ = 1, 240 do W.step(w) end
	expect.eq(w.firstContact, nil)
	expect.near(w.time, 1, 1e-12)
	expect.near(b.wx*b.r13 + b.wy*b.r23 + b.wz*b.r33, spin, 1e-9)
	return b
end

trial("a face turns at the prescribed rate in one free turn per step", function()
	-- With the long axis vertical and no crosswind the air supplies no
	-- torque. Count the work instead of asserting a host-specific wall time.
	local free, turns = B.freeTurn, 0
	B.freeTurn = function(...)
		turns = turns + 1
		return free(...)
	end
	for _, spin in ipairs(spins) do
		local b = flight(spin, 1, true)
		expect.near(b.r11, math.cos(spin), 1e-9)
		expect.near(b.r21, -math.sin(spin), 1e-9)
		-- Replays with the switch off retain the original phase.
		local old = flight(spin, 0, true)
		local n = 240 * W.tune.flightTurns
		local phase = 2 * n * math.atan(spin / (2*n))
		expect.near(old.r11, math.cos(phase), 1e-9)
		expect.near(old.r21, -math.sin(phase), 1e-9)
	end
	expect.eq(turns, 240 * #spins)
end)

local function angle(a, b)
	-- Full attitude including roll. Opposite quaternions describe the same pose.
	local dot = math.abs(a.qw*b.qw + a.qx*b.qx + a.qy*b.qy + a.qz*b.qz)
	return math.deg(2 * math.acos(math.min(dot, 1)))
end

trial("air torque converges in both pitch frames and both step paths", function()
	for _, side in ipairs{"A", "B"} do
		for _, spin in ipairs(spins) do
			local a = flight(spin, 1, true, side)
			local b = flight(spin, 1, false, side)
			local half = flight(spin, 2, true, side)
			local ref = flight(spin, 16, true, side)
			local where = side .. " spin " .. spin
			for _, k in ipairs{"qw","qx","qy","qz","wx","wy","wz"} do
				expect.eq(a[k], b[k], where .. " " .. k)
			end
			local errorDeg = angle(a, ref)
			expect.truthy(errorDeg < 0.002, where .. " angle " .. errorDeg)
			-- Halving the rotational step should reduce the error fourfold.
			expect.truthy(angle(half, ref) < errorDeg / 3 + 0.000005, where)
			local rate = math.sqrt((a.wx-ref.wx)^2 + (a.wy-ref.wy)^2 + (a.wz-ref.wz)^2)
			expect.truthy(rate < 0.0005, where .. " angular speed " .. rate)
		end
	end
end)
