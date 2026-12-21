-- Inkast aim on each measured surface. Measure the simulated rest, in the
-- frame of the launch, with the same pieces and air as the pointer session.
-- Pass --hz=480 to repeat at a finer outer step.
-- Run twice: `lua5.4 tools/courtaim.lua` prints the data for tools/drillaim.lua;
-- `lua5.4 tools/courtaim.lua check` checks markers between the table nodes.
-- Append a scene id (court, mars, beach, snow or neon) to either command.
-- "grass" measures one shared table on Park, Camping and Tournament. Verify
-- each independently with "check day", "check night" and "check tournament".
-- All launches are fixed. The extra angles and carries in a cell sample the
-- range of rebounds a small change of contact pose can produce on a hard floor.
-- Since 1.12.0 every spin is measured each way round as its own row (the table's
-- slideSpins run from -66 to 66 and it is `signed`): the solver is not exactly
-- mirror-symmetric, so a left-spun drill does not rest as a mirrored right-spun one
-- does, and the old rows (the two ways averaged, the roll given the spin's sign) left
-- that difference in every spun inkast. --per=N throws N launches a cell (default 48;
-- 12 before 1.12.0); a clean drill's rest scatters 20 cm to 1 m about its mean, so a
-- cell of 12 left Mars's table, where the scatter is largest, mostly noise.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
local loaded = {}
function import(name)
	if loaded[name] then return end
	loaded[name] = true
	return assert(loadfile(here .. "/../" .. name .. ".lua"))()
end
import "core/world"
dofile(here .. "/pieces.lua")({})
import "tools/drillaim"
local drill, world, flight = tw.drill, tw.world, tw.flight
local t, axes = drill.tune, tw.tune.drillaim
local check, scene, per, deadlineOk = false, "court", 48, false
local grassScenes = { "day", "night", "tournament" }
for _, a in ipairs(arg) do
	if a:match("^%-%-hz=") then
		local hz = tonumber(a:sub(6))
		assert(hz and hz > 0 and hz % 1 == 0, "expected a positive integer step rate")
		world.tune.dt = 1 / hz
	elseif a:match("^%-%-per=") then
		per = tonumber(a:sub(7))
		assert(per and per > 0 and per % 1 == 0, "expected a positive whole number of launches a cell")
	elseif a == "--deadline-ok" then deadlineOk = true
	elseif a == "check" then check = true
	elseif a == "grass" or (tw.scenes.known(a) and a ~= "bw") then scene = a
	else error("expected check or a measured scene id") end
end
local entry = tw.scenes.get(scene == "grass" and "day" or scene)
local surface, law = entry.surface, entry.law
if surface == "grass" then
	if check then
		assert(scene ~= "grass", "choose day, night or tournament for a grass check")
	else
		assert(scene == "grass", "generate the shared grass table with grass")
	end
end
local pitches = {}
local function basePitch(sceneId, seed)
	if sceneId == "court" or sceneId == "neon" then return nil end
	local terrain = pitches[sceneId]
	if not terrain then terrain = {}; pitches[sceneId] = terrain end
	if not terrain[seed] then terrain[seed] = tw.ground.get(seed, sceneId, surface) end
	return terrain[seed]
end
local unsettled = 0
local function rest(x, heading, loft, spin, speed, i, sceneId)
	local l = drill.body(1, 1, spin, {}, loft)
	local base = basePitch(sceneId, (check and 1100 or 1000) + i)
	local w = world.new { scene = sceneId, surface = surface, ground = base, stakes = false, fixtures = false }
	local b = world.launchDrill(w, "k", x, 0, heading, loft, speed, l.noseDown, l.rollLand, l.spin, l.wobble, 0)
	world.run(w)
	if world.completion(w) ~= "rest" then
		unsettled = unsettled + 1
		print(string.format("DEADLINE %s %d %.17g %.17g %.17g %.17g",
			sceneId, (check and 1100 or 1000) + i, heading, loft, spin, speed))
	end
	return b.x - x, b.y, w.firstContact
end

-- The mean rest of `per` launches at a signed spin: along the launch line past the carry,
-- and across it (+ right). The angles and headings are permutations of the carries'
-- order (5 and 7 share no factor with `per`, or the order repeats).
local function stepOf(k)
	local function gcd(a, b) while b ~= 0 do a, b = b, a % b end return a end
	while gcd(k, per) ~= 1 do k = k + 2 end
	return k
end
local function measure(R, loft, spin, phase)
	local along, across, n = 0, 0, 0
	local s5, s7 = stepOf(5), stepOf(7)
	for i = 0, per - 1 do
		local carry = R + ((i + 0.5) / per - 0.5) * 0.8
		local angle = loft + (((i * s5) % per + 0.5) / per - 0.5) * 4
		local heading = (((i * s7) % per + 0.5) / per - 0.5) * 0.8
		local e = math.rad(angle)
		local speed = flight.speedForCarry(carry, e, flight.tune.handHeight - t.landZ, flight.tune.dragK.kubb, law)
		local sn, cs = math.sin(heading), math.cos(heading)
		local sceneId = scene == "grass" and grassScenes[1 + (i + phase) % #grassScenes] or scene
		local x, y = rest(0, heading, angle, spin, speed, i, sceneId)
		along = along + x * sn + y * cs - carry
		across = across + (x * cs - y * sn)
		n = n + 1
	end
	return along / n, across / n
end

-- Finite samples of individual rebounds can put a sharp kink in the
-- range curve. Pool each interior grass centroid equally with the linear
-- prediction from its neighbours. This preserves a linear range response
-- on the uneven carry grid and keeps its two measured endpoints.
local function rangeRow(values)
	local row = {}
	for i, v in ipairs(values) do
		if scene == "grass" and i > 1 and i < #values then
			local r = axes.slideR
			local f = (r[i] - r[i-1]) / (r[i+1] - r[i-1])
			v = 0.5 * (v + (1-f)*values[i-1] + f*values[i+1])
		end
		row[i] = string.format("%.2f", v)
	end
	return "{ " .. table.concat(row, ", ") .. " }"
end

if check then
	-- A held-out grid of marker ranges, handedness and pointing directions.
	-- Compare where the two aims put exactly the same clean hand on this surface.
	for _, calibrated in ipairs { false, true } do
		local aimSurface = (scene == "court" and not calibrated) and "grass" or surface
		local label = aimSurface
		if not calibrated then
			if scene ~= "court" then label = scene == "mars" and "first contact" or "previous" end
			t.measuredAim = nil
		else
			assert(axes.slide[surface] and axes.roll[surface], "install both measured tables before checking")
			t.measuredAim = axes
		end
		local along, across, errors = 0, 0, {}
		for i = 0, 159 do
			local range = 3.7 + (i % 20) * 0.21
			local heading = -0.32 + ((i * 9) % 17) * 0.04
			local loft = 28 + ((i * 7) % 29)
			local spin = ((i * 17) % 131) - 65
			local tx, ty = range * math.sin(heading), range * math.cos(heading)
			local sol = drill.solveAt(tx, ty, 0, loft, {}, 0, aimSurface, spin, law)
			local x, y = rest(0, sol.swivel, loft, spin, sol.speed, i % 20, scene)
			local dx, dy = x - tx, y - ty
			along = along + dx * math.sin(heading) + dy * math.cos(heading)
			across = across + dx * math.cos(heading) - dy * math.sin(heading)
			errors[#errors + 1] = math.sqrt(dx * dx + dy * dy)
		end
		table.sort(errors)
		print(string.format("%s aim on %s: %d markers, along %+.2f m, across %+.2f m, median %.2f m, p90 %.2f m",
			label, scene, #errors, along / #errors, across / #errors, errors[80], errors[144]))
	end
else
	local slide, roll = {}, {}
	for si, spin in ipairs(axes.slideSpins) do
		local slideRows, rollRows = {}, {}
		for li, loft in ipairs(axes.slideLofts) do
			local along, across = {}, {}
			for ri, R in ipairs(axes.slideR) do
				local a, c = measure(R, loft, spin, si + li + ri)
				along[#along + 1] = a
				across[#across + 1] = c
			end
			slideRows[#slideRows + 1] = rangeRow(along)
			rollRows[#rollRows + 1] = rangeRow(across)
		end
		slide[#slide + 1] = "{ -- spin " .. spin .. "\n\t\t\t\t" .. table.concat(slideRows, ",\n\t\t\t\t") .. ",\n\t\t\t},"
		roll[#roll + 1] = "{ -- spin " .. spin .. "\n\t\t\t\t" .. table.concat(rollRows, ",\n\t\t\t\t") .. ",\n\t\t\t},"
	end
	for _, rows in ipairs { slide, roll } do
		print("\t\t" .. surface .. " = {")
		for _, row in ipairs(rows) do print("\t\t\t" .. row) end
		print("\t\t},")
	end
end
-- --deadline-ok: keep a launch that reached the time limit where the engine left it (Mars at
-- 48 a cell, 1.12.0: two table-corner drives, loft 5 to 6 degrees at 12.8 and 13.7 m/s, still
-- tumbling 65 m out at 12 s; no inkast is thrown so). Its DEADLINE line stays in the output.
if deadlineOk and unsettled > 0 then
	print(string.format("-- %d launches reached the time limit and were taken where they stood", unsettled))
else
	assert(unsettled == 0, unsettled .. " throws still moving at the simulation time limit")
end
