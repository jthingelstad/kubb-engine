-- tools/mjref/one.lua: one case of cases.lua through core/world, step by step, the
-- projectile's speed, turn, contacts and lowest point from its first contact (a probe
-- beside chainlog.py, MuJoCo's own step print).
--   lua5.4 tools/mjref/one.lua <case id> [--steps 40] [--mode mech|game] [--set ...] [--cases column]
local M = dofile((arg[0]:match("^(.*)/[^/]*$") or ".") .. "/common.lua")
local world, body = tw.world, tw.body
local id = assert(arg[1], "usage: one.lua <case id>")
local steps, mode = 40, "mech"
for i = 2, #arg do
	if arg[i] == "--steps" then steps = tonumber(arg[i + 1]) end
	if arg[i] == "--mode" then mode = arg[i + 1] end
end
local c
for _, x in ipairs(M.list()) do if x.id == id then c = x end end
assert(c, "no case " .. id)
local w = world.new { surface = M.surface(c.surface, mode), stakes = false, groundSeed = 1 }
local proj
for _, d in ipairs(c.bodies) do
	local p, q, v, a = d.pos, d.quat, d.vel, d.angvel
	if d.projectile or not d.resting then
		local b = world.launch(w, d.kind, d.id, p[1], p[2], p[3], q[1], q[2], q[3], q[4], v[1], v[2], v[3], a[1], a[2], a[3])
		if d.projectile then proj = b end
	else
		world.addPiece(w, { id = d.id, kind = d.kind, x = p[1], y = p[2], z = p[3], qw = q[1], qx = q[2], qy = q[3], qz = q[4] })
	end
end
local b = proj or w.bodies[1]
local first
for s = 1, 3 * 240 do
	world.step(w)
	if not first and w.firstContact then first = s end
	if first and s - first <= steps then
		print(string.format("%3d contacts %2d  v %6.3f %6.3f %6.3f  w %7.2f %7.2f %7.2f  low %.4f  r33 %.3f",
			s - first, w.contacts, b.vx, b.vy, b.vz, b.wx, b.wy, b.wz, body.lowestZ(b), b.r33))
	end
end
