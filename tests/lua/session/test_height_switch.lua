import "session/api"
import "session/session"
import "session/check"
tw.web.session.useTune("pointer")
local T, P = tw.web.throw, tw.plan

local function trial(name, run)
	test("baton height: " .. name, function()
		local old, hand, arc = T.tune.fixedAimHeight, P.tune.flatHand, T.tune.carryArc
		T.tune.fixedAimHeight = true
		local ok, err = pcall(run)
		T.tune.fixedAimHeight, P.tune.flatHand, T.tune.carryArc = old, hand, arc
		if not ok then error(err, 0) end
	end)
end

local function field(side, d, scene)
	local s = T.new { surface = "grass", scene = scene }
	local y = math.max(4.15, d)
	T.prepare(s, { side = side, lineY = 0, forwardY = y - d, projectile = "baton", batonId = "b",
		targets = { "k" }, pieces = {
			{ id = "k", kind = "kubb", x = 1, y = y, half = side == "A" and "B" or "A", role = "field" },
		} })
	return s, y
end

-- Compare against the actual free body, not the aim solver. Omit the target
-- from the world so it cannot change the final samples on the way down.
local function compareArc(side, d, arc, scene)
	local s, y = field(side, d, scene)
	T.setStance(s, side == "A" and 0.85 or 1.15, y - d)
	if arc then T.setArc(s, arc) end
	local p, W = s.sol, tw.world
	local L = T.playerLaunch(s, { back = p.back, releaseAngle = p.release, flickFrac = 1,
		pull = 1, smoothness = 1, how = "stopped" })
	local w = W.new { scene = scene, stakes = false }
	local b = W.launchBaton(w, s.playerX, s.playerY, L.swivel, L.loft, L.speed, L.tumble, L.tilt,
		"b", p.handZ, p.handFwd, L.tip)
	local pts = T.arcPoints(s)
	expect.eq(#pts, T.tune.arcPoints - T.tune.arcSkip + 1)
	local n = 0
	local x, y0, z, t0
	for i, pt in ipairs(pts) do
		local t = p.flightT * (i + T.tune.arcSkip - 1) / T.tune.arcPoints
		while w.time < t and not w.firstContact do
			x, y0, z, t0 = b.x, b.y, b.z, w.time
			W.step(w)
		end
		if w.firstContact then break end
		local f = (t - t0) / (w.time - t0)
		expect.near(pt[1], x + f * (b.x - x), 0.001, "across")
		expect.near(pt[2], y0 + f * (b.y - y0), 0.001, "range")
		expect.near(pt[3], z + f * (b.z - z), 0.001, "height")
		n = n + 1
	end
	expect.truthy(n >= #pts - 1)
end

trial("drawn baton follows the clean launch through still air at every arc sample", function()
	T.tune.carryArc, P.tune.flatHand = true, 1
	for _, side in ipairs { "A", "B" } do
		for _, d in ipairs { 1, 1.5, 1.8, 2, 4, 8 } do
			for _, arc in ipairs { false, 45, 90, 165 } do compareArc(side, d, arc, "day") end
		end
		compareArc(side, 8, 165, "mars")
	end
end)

trial("a free marker crossing the snap radius keeps its line, power, turn and drawn carry", function()
	for _, hand in ipairs { 0, 1 } do
		P.tune.flatHand = hand
		for _, side in ipairs { "A", "B" } do
			for _, d in ipairs { 1, 1.5, 1.8, 2, 4, 8 } do
				for _, arc in ipairs { false, 45 } do
					local s, y = field(side, d)
					if arc then T.setArc(s, arc) end
					-- The automatic stance stays behind the marker. Distance,
					-- angle and inputs are identical across the old boundary.
					local centre = s.sol
					local pts = T.arcPoints(s)
					for _, x in ipairs { 1.249, 1.251 } do
						T.setTarget(s, x, y, false)
						expect.eq(s.markerOnId, nil)
						expect.eq(s.markerX, x)
						expect.eq(s.markerY, y)
						expect.eq(s.playerX, x)
						for _, key in ipairs { "aimZ", "loft", "speed", "back", "tumble", "squareTip" } do
							expect.eq(s.sol[key], centre[key], key)
						end
						local moved = T.arcPoints(s)
						expect.near(moved[#moved][1], x, 1e-9)
						for j = 2, 3 do expect.near(moved[#moved][j], pts[#pts][j], 1e-9) end
					end
				end
			end
		end
	end
end)

trial("with feet set the marker controls the line even when the wood moves", function()
	local s, y = field("A", 1)
	T.setStance(s, 0.9, y - 1)
	T.setTarget(s, 1.01, y, false)
	local before = s.sol
	expect.near(before.swivel, math.atan(0.11, 1), 1e-12)
	-- Moving just the piece past the old threshold must leave both
	-- the release and the preview unchanged.
	local pts = T.arcPoints(s)
	s.snaps[1].x = 1.4
	T.replan(s)
	expect.eq(s.markerX, 1.01)
	expect.eq(s.playerX, 0.9)
	for _, key in ipairs { "swivel", "aimZ", "speed", "back", "tumble" } do
		expect.eq(s.sol[key], before[key], key)
	end
	local same = T.arcPoints(s)
	for j = 1, 3 do expect.eq(same[#same][j], pts[#pts][j]) end
end)

trial("the King objective, explicit practice taps and the throw to go have distinct heights", function()
	local s = T.new()
	T.setTarget(s, 0.01, 4, false)
	expect.eq(T.aimHeight(s, s.markerX, s.markerY, s.markerOnId), P.aimZFor("kubb"))
	T.setTarget(s, 0.01, 4, true)
	expect.eq(s.markerOnId, "king")
	expect.eq(s.markerX, 0)
	expect.eq(T.aimHeight(s, s.markerX, s.markerY, s.markerOnId), P.aimZFor("king"))
	local setup = { side = "A", lineY = 0, projectile = "baton", batonId = "b", targets = { "king" },
		pieces = { { id = "king", kind = "king", x = 0, y = 4 } } }
	T.prepare(s, setup)
	local kingPlan = s.sol
	T.setTarget(s, 0.251, 4, false)
	expect.eq(s.sol.aimZ, kingPlan.aimZ)
	expect.eq(s.sol.speed, kingPlan.speed)
	setup.targets = {}
	T.prepare(s, setup)
	T.setTarget(s, 0, 4, false)
	expect.eq(s.sol.aimZ, 0)
end)

trial("the validator reconstructs a throw between pieces from the action", function()
	local session, json = tw.web.session, tw.web.json
	local s = session.new { mode = "match", seed = 7, cpu = "B",
		start = { year = 2026, month = 12, day = 16, hour = 9, min = 0 } }
	local peer = session.restore(s:snapshot())
	s:setTarget(0.5, 8, false)
	local sol = s.ts.sol
	local L, how = T.playerLaunch(s.ts, { back = sol.back, releaseAngle = sol.release,
		flickFrac = 1, smoothness = 1, shake = 0, pull = 1, how = "stopped" })
	local a = s:throwAction(L, how, { back = sol.back, stop = sol.release, verdicts = L })
	local wire = json.decode(json.encode(a))
	local r = tw.web.check.throw(peer, wire)
	expect.truthy(r.ok, r.why)
	wire.launch.tumble = wire.launch.tumble + 0.5
	expect.eq(tw.web.check.throw(peer, wire).ok, false)
end)
