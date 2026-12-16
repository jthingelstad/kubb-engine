-- Crossing the old two-metre hand boundary once changed a fixed throw
-- from 7.63 to 6.53 m/s and 0.83 to 5.11 rad/s in two millimetres.
import "session/session"
tw.web.session.useTune("pointer")
local P, T = tw.plan, tw.web.throw

local function solve(d, arc, target, meter, reuse)
	return P.solve({ px = 0, py = 0, tx = 0, ty = d, meter = P.meter(meter), surface = "grass",
		aimZ = P.aimZFor(target), release = arc or P.arcFor("baton", d) }, reuse or {})
end

local function release(s, fixed)
	local L = P.launch(s, { back = fixed and 100 or s.back, releaseAngle = s.release,
		cantDeg = fixed and 2 or 0 }, { arcOnly = true }, {})
	return { speed = L.speed, loft = L.loft, turn = L.tumble, tip = L.tip or s.handTip, tilt = L.tilt }
end

local function compare(a, b, scale, tag)
	for k, bound in pairs({ speed = 0.26, turn = 0.4, loft = 0.32, tip = 0.09, tilt = 0.07 }) do
		local delta = math.abs(b[k] - a[k])
		expect.truthy(delta <= scale * bound, tag .. " " .. k .. " changed by " .. delta)
	end
end

test("the short and ordinary hands meet continuously with player power or planned power", function()
	for _, name in ipairs { "easy", "standard", "hard" } do
		for _, target in ipairs { "kubb", "king", false } do
			for _, arc in ipairs { false, 0, 6, 8, 15, 45, 90, 135, 165 } do
				local last, fixed
				for cm = 149, 201 do
					local s = solve(cm / 100, arc, target or nil, name)
					local a, b = release(s), release(s, true)
					local tag = name .. "/" .. tostring(target) .. "/" .. tostring(arc) .. "/" .. cm
					if last then compare(last, a, 1, tag); compare(fixed, b, 1, tag) end
					last, fixed = a, b
				end
				for _, d in ipairs { 1.5, 2 } do
					local a = solve(d - 0.001, arc, target or nil, name)
					local b = solve(d + 0.001, arc, target or nil, name)
					compare(release(a, true), release(b, true), 0.2, "join at " .. d)
					compare(release(a), release(b), 0.2, "join at " .. d)
				end
			end
		end
	end
end)

test("the transition clears when the same plan is reused outside it", function()
	local s = solve(1.75, 8, "kubb")
	expect.near(s.armShare, 0.5)
	for _, d in ipairs { 1, 1.5, 2, 4, 8 } do
		solve(1.75, 8, "kubb", nil, s)
		solve(d, 8, "kubb", nil, s)
		expect.eq(s.armShare, nil)
		expect.eq(s.bowlRate, nil)
		local fresh = release(solve(d, 8, "kubb"))
		for k, v in pairs(release(s)) do expect.eq(v, fresh[k]) end
	end
end)

test("the default baton reaches a clear standing target before grass throughout the transition", function()
	for _, side in ipairs { "A", "B" } do
		for cm = 150, 200, 5 do
			local line = 4.5 - cm / 100
			local s = T.new { surface = "grass" }
			T.prepare(s, { side = side, lineY = 0, forwardY = line, advY = line,
				projectile = "baton", batonId = "b", targets = { "k" }, pieces = {
					{ id = "k", kind = "kubb", x = 1.32, y = 4.5, half = side == "A" and "B" or "A", role = "field" },
					{ id = "king", kind = "king", x = 0, y = 4 },
				} })
			T.setTarget(s, 1.32, 4.5, false)
			T.setStance(s, 1.32, line)
			local L, how = T.playerLaunch(s, { back = s.sol.back, releaseAngle = s.sol.release })
			local _, r = T.fire(s, L, how)
			expect.eq(r.firstContact.with, "k", side .. cm)
			expect.eq(r.toppled[1], "k")
			expect.eq(r.completion, "rest")
		end
	end
end)

test("the transition projects the face from the actual planned arrival", function()
	local s = solve(1.8, nil, "kubb")
	local L = release(s)
	local angle = L.tip + L.turn * s.touchT
	expect.near(s.arrival, angle, 1e-8)
	local z = P.aimZFor("kubb")
	local bowl = z + (tw.flight.tune.nearAimZ - z) * s.nearShare
	local mid = 2 * tw.body.kinds.kubb.hz * P.tune.squareMidShare
	local face = mid + (z - mid) * math.abs(math.cos(angle))
	expect.near(s.aimZ, bowl + s.armShare * (face - bowl), 1e-6)
end)
