-- Where in the step a touch falls (docs/notes/physics.md "A glance at a top corner"): a
-- filed report's last throw replayed through the session as tools/reportprobe.lua replays
-- it, n times, the thrown piece each time started k/n of a step earlier (its pose taken
-- back along its velocity and turn, its fall by g), so the 240 Hz step meets the touch at
-- n different phases. For each phase, the watched piece's tilt from upright at rest
-- (degrees) and whether it fell. An outcome that changes with the phase depends on where
-- the step falls. The report is private: pass its JSON (decompressed) on the command line;
-- nothing of it is written anywhere. A measuring tool: it changes nothing in the engine.
--
--   lua5.4 tools/phaseprobe.lua <report.json> --watch b2 [--phases 8]
--     [--trace k] (phase k's contacts between the thrown piece and the watched one)
--     [--set body.batonEnd=1] [--set world.atTouch=1] [--set collide.batonRound=0.0025]
local here = arg[0]:match("^(.*)/[^/]*$") or "."
local sourceDir = here .. "/.."
local imported = {}
function import(name)
	if imported[name] then return nil end
	imported[name] = true
	return assert(loadfile(sourceDir .. "/" .. name .. ".lua"))()
end
import "session/session"
import "session/json"
local session, json = tw.web.session, tw.web.json
if session.useTune then session.useTune("pointer") end
local world, body, quat = tw.world, tw.body, tw.quat
local fmt, deg, acos, sqrt = string.format, math.deg, math.acos, math.sqrt

local path = assert(arg[1], "usage: phaseprobe.lua <report.json> --watch id")
local watch, phases, trace = nil, 8, nil
local i = 2
while i <= #arg do
	local a, v = arg[i], arg[i + 1]
	if a == "--watch" then watch = v
	elseif a == "--phases" then phases = tonumber(v)
	elseif a == "--trace" then trace = tonumber(v)
	elseif a == "--set" then
		-- --set world.name=value (or body., collide., plan.): a tune for this run
		local mod, key, val = v:match("^(%a+)%.([%w_]+)=(.+)$")
		local t = mod == "world" and world.tune or (tw[mod] and tw[mod].tune)
		assert(t and t[key] ~= nil, "--set world|body|collide|plan.name=value: " .. v)
		t[key] = tonumber(val)
	else error("unknown option " .. a) end
	i = i + 2
end
assert(watch, "--watch id")

local f = assert(io.open(path, "r"))
local doc = json.decode(f:read("a"))
f:close()
local r = doc.report or doc
local before = r.snapshots and r.snapshots.before
local act = r.lastThrow and r.lastThrow.action or r.last
assert(before and act, "the report has no `before` snapshot or last action")

local dt = world.tune.dt
local step0 = world.step
local row = {}
for k = 0, phases - 1 do
	local tau = k * dt / phases
	local s = session.restore(before)
	s:need()
	local W, piece
	world.step = function(w)
		if W ~= w then
			W = w
			piece = w.byId[watch]
			local b = w.projectile
			if b and tau > 0 then
				-- started tau earlier: back along its velocity and turn, its fall undone
				b.x, b.y, b.z = b.x - b.vx * tau, b.y - b.vy * tau, b.z - b.vz * tau - 0.5 * world.tune.g * tau * tau
				b.vz = b.vz + world.tune.g * tau
				local wn = sqrt(b.wx * b.wx + b.wy * b.wy + b.wz * b.wz)
				if wn > 0 then
					local qw, qx, qy, qz = quat.fromAxisAngle(b.wx / wn, b.wy / wn, b.wz / wn, -wn * tau)
					qw, qx, qy, qz = quat.mul(qw, qx, qy, qz, b.qw, b.qx, b.qy, b.qz)
					body.setPose(b, b.x, b.y, b.z, qw, qx, qy, qz)
				end
			end
		end
		step0(w)
		if trace == k and piece and w.projectile then
			-- (--trace k) the contacts between the thrown piece and the watched one, step by step
			local C, pj = tw.collide.C, w.projectile
			for ci = 1, C.n do
				local A, B = C.A[ci], C.B[ci]
				if (A == pj and B == piece) or (A == piece and B == pj) then
					print(fmt("  t %.4f %s-%s p (%.3f %.3f %.4f) n (%+.2f %+.2f %+.2f) sep %+.4f  baton v %.2f w %.1f", w.time,
						A.id, B.id, C.px[ci], C.py[ci], C.pz[ci], C.nx[ci], C.ny[ci], C.nz[ci], C.sep[ci],
						sqrt(pj.vx * pj.vx + pj.vy * pj.vy + pj.vz * pj.vz), sqrt(pj.wx * pj.wx + pj.wy * pj.wy + pj.wz * pj.wz)))
				end
			end
		end
		return w
	end
	s:apply(act)
	world.step = step0
	local up = piece and piece.r33 or 1
	if up > 1 then up = 1 elseif up < -1 then up = -1 end
	row[#row + 1] = fmt("%.0f%s", deg(acos(up)), (piece and piece.toppled) and " x" or "")
end
local fell = 0
for _, c in ipairs(row) do if c:find("x") then fell = fell + 1 end end
print(fmt("%s by phase (eighths of a step: tilt at rest, degrees; x fell): %s; fell %d of %d",
	watch, table.concat(row, " | "), fell, phases))
