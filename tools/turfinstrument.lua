-- Guided vertical impacts on initially flat rooted turf. See docs/notes/turf-instruments.md.
local instruments = {
	aaa = {mass = 20, radius = .035, height = .055, drops = 3, spring = 2e6},
	clegg = {mass = .5, radius = .025, height = .55, drops = 4},
	clegg60 = {mass = .5, radius = .025, height = .60, drops = 1},
	clegg225 = {mass = 2.25, radius = .025, height = .455, drops = 1},
	f355 = {mass = 9.1, radius = math.sqrt(.0129 / math.pi), height = .610, drops = 3},
}
local name, model = arg[1] or "aaa", arg[2] or "halfspace"
local instrument = assert(instruments[name], "unknown instrument")
local function numberAt(index, default)
	if not arg[index] then return default end
	return assert(tonumber(arg[index]), "expected a number at argument " .. index)
end
local dt = numberAt(3, 10) * 1e-6
assert(dt > 0, "time step must be positive")
local radius, spring = instrument.radius, instrument.spring
local reaction, state
if model == "halfspace" or model == "bonded" then
	local modulus, rings = numberAt(4, 20), numberAt(5, 24)
	local thickness = model == "bonded" and numberAt(6, 30) * .001 or nil
	local poisson = numberAt(7, .35)
	assert(modulus > 0 and rings >= 2 and rings % 1 == 0, "expected positive modulus and integer annulus count")
	assert(not thickness or thickness > 0, "expected positive substrate thickness")
	assert(poisson > -1 and poisson < .5, "Poisson ratio must be between -1 and 0.5")
	reaction, state = dofile("tools/turfhalfspace.lua").make(radius, not spring, modulus * 1e6, thickness, poisson, rings)
	print(("fixture=%s substrate=%s E*=%.1f MPa rings=%d dt=%.1f us"):format(name, model, modulus, rings, dt * 1e6))
elseif model == "profile" or model == "spread" then
	local exponent = numberAt(4, 2)
	reaction, state = dofile("tools/turfprofile.lua")(radius, not spring, model == "spread", exponent)
	print(("fixture=%s profile=%s exponent=%.2f dt=%.1f us"):format(name, model, exponent, dt * 1e6))
else
	error("expected halfspace, bonded, profile or spread")
end

local g, mass = 9.81, instrument.mass
-- The AAA foot carries half the mass of its 0.8 kg spring.
local footMass = spring and .4 + .8 / 2 or mass
local upperMass = mass - footMass
local function staticDepth(target)
	for microns = 0, 30000, 25 do
		local depth = microns * 1e-6
		if reaction(depth, 0, true) >= target then return depth end
	end
	error("static preload exceeded the 30 mm reference sweep")
end

-- The F355 baseline is taken under 6.8 kPa. Its specified theoretical height
-- sets speed at impact, so each drop starts where the worn surface first reacts.
if name == "f355" then staticDepth(6800 * math.pi * radius^2) end
local function firstContact()
	-- Bracket the unloaded surface without making a large trial penetration.
	local lo, hi = 0, .001
	while reaction(hi, 0, false) == 0 do
		lo, hi = hi, 2 * hi
		assert(hi < instrument.height, "could not find a contact surface")
	end
	for _ = 1, 32 do
		local mid = (lo + hi) / 2
		if reaction(mid, 0, false) > 0 then hi = mid else lo = mid end
	end
	return lo
end

-- Four-pole Butterworth data channel at 1650 Hz, split into its two
-- conjugate-pole pairs. The free-falling theoretical acceleration is -1 g.
local function filterSection(quality)
	assert(dt < .5 / 1650, "time step too large for the 1650 Hz data channel")
	local k = math.tan(math.pi * 1650 * dt)
	local norm = 1 / (1 + k / quality + k * k)
	local b = k * k * norm
	local a1, a2 = 2 * (k * k - 1) * norm, (1 - k / quality + k * k) * norm
	local x1, x2, y1, y2 = -1, -1, -1, -1
	return function(x)
		local y = b * (x + 2 * x1 + x2) - a1 * y1 - a2 * y2
		x2, x1, y2, y1 = x1, x, y1, y
		return y
	end
end

local function drop()
	-- Initially at pristine grade following free fall from the prescribed lift.
	-- Successive drops on this spot retain the pressures reached on earlier drops.
	local reference = spring and staticDepth(mass * g) or 0
	local depth = name == "f355" and firstContact() or 0
	local upperDepth = depth
	local filterA, filterB, filteredPeak
	if name == "f355" then
		filterA = filterSection(1 / (2 * math.cos(math.pi / 8)))
		filterB = filterSection(1 / (2 * math.cos(3 * math.pi / 8)))
		filteredPeak = -1
	end
	local speed = math.sqrt(2 * g * (instrument.height - reference))
	local upperSpeed = speed
	local maxSpeed, minSpeed, depthAtMaxSpeed = speed, speed, 0
	local maxUpperDepth, maxDepth, peak = 0, 0, 0
	local function acceleration()
		local force = reaction(depth, speed, true)
		if spring then
			local springForce = spring * (upperDepth - depth)
			return g + (springForce - force) / footMass, g - springForce / upperMass
		end
		return g - force / mass, g - force / mass
	end
	local lower, upper = acceleration()
	for _ = 0, math.ceil(.15 / dt) do
		local inertial = mass * (g - upper)
		peak = math.max(peak, inertial)
		if filterA then filteredPeak = math.max(filteredPeak, filterB(filterA(-upper / g))) end
		if upperSpeed > maxSpeed then maxSpeed, depthAtMaxSpeed = upperSpeed, upperDepth end
		minSpeed = math.min(minSpeed, upperSpeed)
		maxUpperDepth = math.max(maxUpperDepth, upperDepth)
		maxDepth = math.max(maxDepth, depth)
		if upperSpeed < 0 and inertial < mass * g then
			local residual, extrapolated, maximumReference = state()
			print(("maximum calibration-equivalent indentation %.3f mm, extrapolated %s, residual %.3f mm")
				:format(maximumReference, tostring(extrapolated), 1000 * residual))
			if spring then
				local restitution = 100 * (minSpeed / maxSpeed)^2
				local deformation = maxUpperDepth - depthAtMaxSpeed - (peak - mass * g) / spring
				return ("energy return %.3f%%, deformation %.3f mm, force reduction %.3f%%, peak %.2f N, preload %.3f mm")
					:format(restitution, 1000 * deformation, 100 * (1 - peak / 6760), peak, 1000 * reference)
			end
			local raw = peak / (mass * g) - 1
			local peakReport = filteredPeak and ("Gmax %.2f g (unfiltered %.2f g)"):format(filteredPeak, raw) or ("Gmax %.2f g"):format(raw)
			return ("%s, peak %.2f N, maximum indentation %.3f mm"):format(peakReport, peak, 1000 * maxDepth)
		end
		speed = speed + .5 * dt * lower
		upperSpeed = upperSpeed + .5 * dt * upper
		depth = depth + dt * speed
		upperDepth = upperDepth + dt * upperSpeed
		lower, upper = acceleration()
		speed = speed + .5 * dt * lower
		upperSpeed = upperSpeed + .5 * dt * upper
	end
	error("instrument did not rebound within 150 ms")
end

for i = 1, instrument.drops do
	local result = drop()
	print(("drop %d %s"):format(i, result))
end
