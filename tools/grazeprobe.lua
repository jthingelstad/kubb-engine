-- How much a glancing blow's outcome depends on where the 240 Hz step falls
-- (docs/notes/physics.md "The real pieces", "A glance at a top corner"). n seeded grazes: a
-- baton coming down at 7 to 10 m/s (1 to 4 m/s down, pitched up to 17 degrees, turning up
-- to 20 rad/s) onto the top 1 to 13 mm of a standing kubb (flat grass, plumb, turned 0 to
-- 46 degrees, struck up to 4.5 cm off its centre line; seven in ten held by a kubb lying
-- behind it), each thrown at 8 phases of a step (started k/8 of a step later). Reported:
-- the share of grazes whose kubb fell in some phases and stood in others (the outcome
-- depends on the step's phase), and the share of all throws that fell. A measuring tool:
-- it changes nothing in the engine.
--
--   lua5.4 tools/grazeprobe.lua [--n 200] [--seed 12345] [--phases 8] [--set world.atTouch=1] ...
--     (--phases n: n phases, started k/n of a step later; 7 does not line up with 8 substeps)
--     [--faithful] (tune/faithful.lua and tune/faithfulplan.lua applied first; --set then
--     overrides them)
local here = arg[0]:match("^(.*)/[^/]*$") or "."
local sourceDir = here .. "/.."
local imported = {}
function import(name)
	if imported[name] then return nil end
	imported[name] = true
	return assert(loadfile(sourceDir .. "/" .. name .. ".lua"))()
end
import "core/tw"
import "core/world"
local world, quat = tw.world, tw.quat
local fmt = string.format

local n, seed, phases = 200, 12345, 8
local sets = {}
local i = 1
while i <= #arg do
	local a, v = arg[i], arg[i + 1]
	if a == "--n" then n = tonumber(v)
	elseif a == "--seed" then seed = tonumber(v)
	elseif a == "--phases" then phases = tonumber(v)
	elseif a == "--faithful" then
		import "tune/faithful"
		tw.tune.faithful.apply()
		import "tune/faithfulplan"
		tw.tune.faithfulplan.apply()
		i = i - 1
	elseif a == "--set" then sets[#sets + 1] = v
	else error("unknown argument " .. a) end
	i = i + 2
end
for _, v in ipairs(sets) do
	local mod, key, val = v:match("^(%a+)%.([%w_]+)=(.+)$")
	local t = mod == "world" and world.tune or (tw[mod] and tw[mod].tune)
	assert(t and t[key] ~= nil, "--set world|body|collide.name=value: " .. v)
	t[key] = tonumber(val)
end
world.tune.seatOn = 0   -- (plumb: the seat's lean would be a second variable)

local LYING = { quat.fromAxisAngle(0, 1, 0, math.pi / 2) }
local function run(c, phase)
	local pieces = { { id = "k", kind = "kubb", x = 0, y = 1, yaw = c.yaw } }
	if c.brace then
		pieces[2] = { id = "l", kind = "kubb", x = 0, y = 1 + 0.035 + 0.0355 + 0.002,
			qw = LYING[1], qx = LYING[2], qy = LYING[3], qz = LYING[4] }
	end
	local w = world.new { surface = "grass", stakes = false, texture = false, pieces = pieces }
	local k = w.byId.k
	local dt = world.tune.dt
	local t = 6 * dt + phase * dt / phases
	local y = 1 - 0.035 - 0.15 - c.vy * t + 0.01
	local z = 0.15 + 0.022 - c.low - c.vz * t
	local qw, qx, qy, qz = quat.fromAxisAngle(1, 0, 0, -math.pi / 2 + c.pitch)
	local b = world.launch(w, "baton", "b", c.x, y, z, qw, qx, qy, qz, 0, c.vy, c.vz, c.w, 0, 0)
	w.projectile = b
	while not world.isAtRest(w) and w.time < 4 do world.step(w) end
	return k.toppled, k.touched
end

local s = seed
local function rnd() s = (s * 1103515245 + 12345) % 2147483648 return s / 2147483648 end
local mixed, touched, fell, throws = 0, 0, 0, 0
for _ = 1, n do
	local c = { yaw = rnd() * 0.8, x = (rnd() - 0.5) * 0.09, low = 0.001 + rnd() * 0.012, vy = 7 + rnd() * 3,
		vz = -1 - rnd() * 3, pitch = (rnd() - 0.5) * 0.6, w = -(rnd() * 20), brace = rnd() < 0.7 }
	local f, hit = 0, false
	for p = 0, phases - 1 do
		local top, t = run(c, p)
		if top then f = f + 1 end
		if t then hit = true end
	end
	throws = throws + phases
	fell = fell + f
	if hit then touched = touched + 1 end
	if f > 0 and f < phases then mixed = mixed + 1 end
end
print(fmt("grazeprobe seed %d, %d grazes x %d phases: touched %d; outcome depends on the phase %d (%.1f%% of those touched); fell %.1f%% of throws",
	seed, n, phases, touched, mixed, 100 * mixed / math.max(1, touched), 100 * fell / throws))
