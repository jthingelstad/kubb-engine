-- Inkast aim on each measured surface. Measure the simulated rest, in the
-- frame of the launch, with the same pieces and air as the pointer session.
-- Run twice: `lua5.4 tools/courtaim.lua` prints the data for tune/drillaim;
-- `lua5.4 tools/courtaim.lua check` checks markers between the table nodes.
-- Append a scene id (court, mars, beach, snow or neon) to either command.
-- All launches are fixed. The extra angles and carries in a cell sample the
-- range of rebounds a small change of contact pose can produce on a hard floor.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
local loaded = {}
function import(name)
	if loaded[name] then return end
	loaded[name] = true
	return assert(loadfile(here .. "/../" .. name .. ".lua"))()
end
import "core/world"
dofile(here .. "/pieces.lua")({})
local drill, world, flight = tw.drill, tw.world, tw.flight
local t, axes = drill.tune, tw.tune.drillaim
local check, scene = false, "court"
for _, a in ipairs(arg) do
	if a == "check" then check = true
	elseif a == "court" or a == "mars" or a == "beach" or a == "snow" or a == "neon" then scene = a
	else error("expected check or a measured scene id") end
end
local entry = tw.scenes.get(scene)
local surface, law = entry.surface, entry.law
local pitches = {}
if scene ~= "neon" and scene ~= "court" then
	-- Keep the twelve training terrains or twenty separate verification terrains
	-- resident. Calibrate throws on unobstructed ground.
	for i = 0, (check and 19 or 11) do
		pitches[i] = tw.ground.get((check and 1100 or 1000) + i, scene, surface)
	end
end
local unsettled = 0
local function rest(x, heading, loft, spin, speed, i)
	local l = drill.body(1, 1, spin, {}, loft)
	local w = world.new { scene = scene, surface = surface, ground = pitches[i], stakes = false, fixtures = false }
	local b = world.launchDrill(w, "k", x, 0, heading, loft, speed, l.noseDown, l.rollLand, l.spin, l.wobble, 0)
	world.run(w)
	if b.awake then unsettled = unsettled + 1 end
	return b.x - x, b.y
end

local function measure(R, loft, spin)
	local along, across, n = 0, 0, 0
	for i = 0, 11 do
		local carry = R + ((i + 0.5) / 12 - 0.5) * 0.8
		local angle = loft + (((i * 5) % 12 + 0.5) / 12 - 0.5) * 4
		local heading = (((i * 7) % 12 + 0.5) / 12 - 0.5) * 0.8
		local e = math.rad(angle)
		local speed = flight.speedForCarry(carry, e, flight.tune.handHeight - t.landZ, flight.tune.dragK.kubb, law)
		local sn, cs = math.sin(heading), math.cos(heading)
		for _, sign in ipairs(spin == 0 and { 1 } or { -1, 1 }) do
			local x, y = rest(0, heading, angle, sign * spin, speed, i)
			along = along + x * sn + y * cs - carry
			across = across + sign * (x * cs - y * sn)
			n = n + 1
		end
	end
	return along / n, across / n
end

if check then
	-- A held-out grid of marker ranges, handedness and pointing directions.
	-- Compare where the two aims put exactly the same clean hand on this surface.
	for _, calibrated in ipairs { false, true } do
		local aimSurface = (scene == "court" and not calibrated) and "grass" or surface
		local label = aimSurface
		if scene ~= "court" and not calibrated then
			label = scene == "mars" and "first contact" or "previous"
			t.measuredAim = nil
		else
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
			local x, y = rest(0, sol.swivel, loft, spin, sol.speed, i % 20)
			local dx, dy = x - tx, y - ty
			along = along + dx * math.sin(heading) + dy * math.cos(heading)
			across = across + dx * math.cos(heading) - dy * math.sin(heading)
			errors[#errors + 1] = math.sqrt(dx * dx + dy * dy)
		end
		table.sort(errors)
		print(string.format("%s aim on %s: %d markers, along %+.2f m, across %+.2f m, median %.2f m, p90 %.2f m",
			label, surface, #errors, along / #errors, across / #errors, errors[80], errors[144]))
	end
else
	local slide, roll = {}, {}
	for _, spin in ipairs(axes.slideSpins) do
		local slideRows, rollRows = {}, {}
		for _, loft in ipairs(axes.slideLofts) do
			local along, across = {}, {}
			for _, R in ipairs(axes.slideR) do
				local a, c = measure(R, loft, spin)
				along[#along + 1] = string.format("%.2f", a)
				across[#across + 1] = string.format("%.2f", c)
			end
			slideRows[#slideRows + 1] = "{ " .. table.concat(along, ", ") .. " }"
			rollRows[#rollRows + 1] = "{ " .. table.concat(across, ", ") .. " }"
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
assert(unsettled == 0, unsettled .. " throws still moving at the simulation time limit")
