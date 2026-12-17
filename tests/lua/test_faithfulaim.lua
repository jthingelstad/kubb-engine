-- The throw plan with the faithful pieces (2026-11-28; docs/notes/throw.md "The aim with the
-- real pieces"): the set of tune/faithful.lua (nominal masses, the baton's flat end
-- with its rim, rounded blocks, the seated base) and the plan's values for it
-- (tune/faithfulplan.lua: the drag read from the masses), switched on for each test and put
-- back after, as the session throws (plan.solve, plan.launch, the baton leaning as the
-- square arrival lets go of it). The core's defaults are never changed here: off, every
-- other test runs on the 1.5.0 pieces and plan.
import "core/tw"
import "core/throwplan"
import "core/autothrow"
import "core/world"
import "core/body"
import "core/flight"
import "tune/faithful"
import "tune/faithfulplan"
local plan, autothrow, world, body, flight = tw.plan, tw.autothrow, tw.world, tw.body, tw.flight
local faithful, fplan = tw.tune.faithful, tw.tune.faithfulplan
local abs, deg, atan, sin, cos, pi, floor = math.abs, math.deg, math.atan, math.sin, math.cos, math.pi, math.floor

-- fn with the faithful set and the plan's values for it in the core's tables, put back after
local function withFaithful(fn)
	return function()
		local saved = { body = {}, world = {}, drag = {} }
		for k, v in pairs(faithful.body) do saved.body[k] = body.tune[k]; body.tune[k] = v end
		for k, v in pairs(faithful.world) do saved.world[k] = world.tune[k]; world.tune[k] = v end
		local dk = flight.tune.dragK
		for kind, k in pairs(dk) do saved.drag[kind] = k end
		fplan.refreshDrag()
		local ok, err = pcall(fn)
		for k, v in pairs(saved.body) do body.tune[k] = v end
		for k, v in pairs(saved.world) do world.tune[k] = v end
		for kind, k in pairs(saved.drag) do dk[kind] = k end
		if not ok then error(err, 0) end
	end
end

local PY = 1
-- the computer's clean throw at a lone kubb d m away (its level's arc and plan, a clean
-- swing, no nerves), or a person's dead-centre swing on the standard meter (meter true)
local function cleanThrow(d, meter)
	local q = { projectile = "baton", px = 0, py = PY, tx = 0, ty = PY + d, aimZ = plan.aimZFor("kubb") }
	if meter then
		q.meter, q.release = plan.meter(), plan.arcFor("baton", d)
	else
		q.level = autothrow.cpuLevel("club")
		q.release = tw.cpu.knows("drive", "club") and plan.arcFor("baton", d) or plan.sharedArcFor(d)
	end
	local sol = plan.solve(q, {})
	local sw = autothrow.swing(sol, autothrow.rng(1), 0, {})
	return sol, plan.launch(sol, sw, {}, {})
end

-- Throw it at the kubb (turned yaw, the turf's texture seeded): whether it fell, the first
-- touch ("k" or "ground"), its height on the kubb (m from its bottom) and the baton's
-- attitude then, degrees off level end on. Also return the delay to first wood.
local function throwAt(d, sol, L, yaw, gseed)
	local w = world.new { surface = "grass", stakes = false, groundSeed = gseed,
		pieces = { { id = "k", kind = "kubb", x = 0, y = PY + d, yaw = yaw } } }
	local b = world.launchBaton(w, 0, PY, L.swivel, L.loft, L.speed, L.tumble, L.tilt, "baton",
		sol.handZ, sol.handFwd, L.tip or sol.handTip)
	local dx, dy = sin(L.swivel), cos(L.swivel)
	local k = w.byId.k
	local first, h, off
	local r13, r23, r33
	for _ = 1, 8 * 240 do
		r13, r23, r33 = b.r13, b.r23, b.r33
		world.step(w)
		if not first and w.firstContact then
			local fc = w.firstContact
			first = fc.with
			off = abs((deg(atan(r13 * dx + r23 * dy, r33)) % 180) - 90)
			if first == "k" then
				local px, py, pz = fc.x - k.x, fc.y - k.y, fc.z - k.z
				h = k.r13 * px + k.r23 * py + k.r33 * pz + body.kinds.kubb.hz
			end
		end
		if world.isAtRest(w) then break end
	end
	local delay = w.firstHit and w.firstHit.t - w.firstContact.t
	return k.toppled, first, h, off, delay
end

test("faithful plan: the drag follows the masses, and is the core's own at the core's", function()
	expect.near(fplan.dragFor("baton"), flight.tune.dragK.baton, 0, "the core's pieces: baton")
	expect.near(fplan.dragFor("kubb"), flight.tune.dragK.kubb, 0, "the core's pieces: kubb")
	withFaithful(function()
		local function check(batonMass, kubbMass)
			local dk = flight.tune.dragK
			expect.near(dk.baton, 0.0118 * 0.25 / batonMass, 1e-12, "baton drag")
			expect.near(dk.kubb, 0.0194 * 0.40 / kubbMass, 1e-12, "kubb drag")
			local function pitch() return world.new { surface = "grass", stakes = false, pieces = {} } end
			local b = world.launchBaton(pitch(), 0, 0, 0, 20, 8, 5, 0)
			local k = world.launchKubb(pitch(), "k", 0, 0, 0, 20, 8, 5)
			expect.eq(b.m, batonMass)
			expect.eq(k.m, kubbMass)
			expect.eq(b.dragK, dk.baton, "baton plan and world")
			expect.eq(k.dragK, dk.kubb, "kubb plan and world")
		end
		check(0.25, 0.40)
		-- Preserve the inverse-mass comparison with the legacy estimates.
		body.tune.realWeights = 1
		fplan.refreshDrag()
		check(0.32, 0.46)
	end)()
	expect.eq(flight.tune.dragK.baton, 0.0118, "put back")
	expect.eq(flight.tune.dragK.kubb, 0.0194, "put back")
end)

test("faithful pieces: the computer's clean throw fells a lone kubb every time from 1 to 8 m", withFaithful(function()
	local yr = plan.rng(7)
	for _, d in ipairs { 1, 2, 3, 4, 5, 5.27, 6, 7, 8 } do
		local sol, L = cleanThrow(d)
		local down, n = 0, 8
		for _ = 1, n do
			local fell = throwAt(d, sol, L, yr.next() * pi / 2, floor(1 + yr.next() * 1e6))
			if fell then down = down + 1 end
		end
		expect.eq(down, n, string.format("%.2f m: felled", d))
	end
end))

test("faithful pieces: a person's dead-centre swing fells a lone kubb every time at 5.27 and 8 m", withFaithful(function()
	local yr = plan.rng(9)
	for _, d in ipairs { 5.27, 8 } do
		local sol, L = cleanThrow(d, true)
		for i = 1, 8 do
			local fell = throwAt(d, sol, L, yr.next() * pi / 2, floor(1 + yr.next() * 1e6))
			expect.truthy(fell, string.format("%.2f m, throw %d", d, i))
		end
	end
end))

test("faithful pieces: the square arrival still meets the kubb first, level and end on, into its face", withFaithful(function()
	local yr = plan.rng(13)
	for _, d in ipairs { 2, 3, 4, 6, 8 } do
		local sol, L = cleanThrow(d, true)
		expect.truthy(sol.square, string.format("%.0f m: planned square", d))
		expect.truthy(L.tip and L.tip > 0 or d < 2.5, string.format("%.0f m: leaning", d))
		for _ = 1, 3 do
			local fell, first, h, off = throwAt(d, sol, L, yr.next() * pi / 2, floor(1 + yr.next() * 1e6))
			expect.eq(first, "k", string.format("%.0f m: the first touch", d))
			expect.truthy(off < 8, string.format("%.0f m: %.1f degrees off level", d, off))
			-- into the face, under the top (15 cm) and over the foot
			expect.truthy(h > 0.05 and h < 0.145, string.format("%.0f m: met %.1f cm up", d, 100 * h))
			expect.truthy(fell, string.format("%.0f m: felled", d))
		end
	end
end))

test("faithful pieces: the upright plan (beginner) is unchanged by them and still sane", withFaithful(function()
	for _, name in ipairs { "beginner" } do
		local sol = plan.solve({ projectile = "baton", px = 0, py = PY, tx = 0, ty = PY + 5, aimZ = plan.aimZFor("kubb"),
			level = autothrow.cpuLevel(name), release = plan.sharedArcFor(5) }, {})
		expect.truthy(not sol.square, name .. ": not square")
		local L = plan.launch(sol, autothrow.swing(sol, autothrow.rng(1), 0, {}), {}, {})
		expect.eq(L.tip, nil, name .. ": upright")
		local fell = throwAt(5, sol, L, 0, 3)
		expect.truthy(fell, name .. ": a clean throw at 5 m fells it")
	end
end))

-- What the tools did until 2026-11-28 (topprobe, aimsweep, meterprobe, driveprobe and the
-- fuzz's aim throw): the square plan launched upright, without the lean it was solved for.
-- It arrives a quarter turn off and lands end first short of the kubb. With
-- the rounded profile it can still fell the kubb after the turf deflects it.
test("faithful pieces: a square plan launched upright (no lean) is not the throw the plan made", withFaithful(function()
	local sol, L = cleanThrow(8)
	expect.truthy(L.tip and L.tip > 1, "the 8 m plan leaves the hand near flat")
	local down, wood, _, level, delay = throwAt(8, sol, L, 0, 3)
	expect.eq(wood, "k", "planned lean: wood first")
	expect.eq(delay, 0)
	expect.truthy(down and level < 2, "planned lean: level hit")
	L.tip = nil
	local fell, first, _, off, late = throwAt(8, sol, L, 0, 3)
	expect.eq(first, "ground", "upright: the turf first")
	expect.truthy(off > 80, string.format("upright: %.0f degrees off level", off))
	expect.truthy(fell and late > 0.020 and late < 0.035, "upright: wood only after the bounce")
end))
