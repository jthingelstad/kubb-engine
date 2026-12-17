-- The pin is the same short, flat-ended rod in the pitch and at contact.
import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local body, world, collide = tw.body, tw.world, tw.collide
local C, pin, baton = collide.C, tw.piece.kinds.stake, tw.piece.kinds.baton
local gaps = { -0.0001, 0, 0.0001 }

local function rounded(name, fn)
	test("pin contacts: " .. name, function()
		local old, height = body.tune.rounded, world.tune.stakeHeight
		body.tune.rounded = 1
		collide.reset()
		local ok, err = pcall(fn)
		collide.reset()
		body.tune.rounded, world.tune.stakeHeight = old, height
		if not ok then error(err, 0) end
	end)
end

-- Check the closest pair of surfaces. The generator may put either piece
-- first. Read the normal from b to a without prescribing a contact count.
local function check(generate, a, b, gap, nx, ny, nz, label)
	collide.reset()
	generate(a, b, 0.001)
	local pair = a.kind .. " against " .. b.kind .. (label or "")
	expect.truthy(C.n > 0, pair .. " missing contact at gap " .. gap)
	local i = 1
	for j = 2, C.n do if C.sep[j] < C.sep[i] then i = j end end
	local sign = C.A[i] == a and 1 or -1
	expect.near(C.sep[i], gap, 1e-7, pair)
	expect.near(sign * (C.nx[i] * nx + C.ny[i] * ny + C.nz[i] * nz), 1, 1e-6, pair .. " normal")
end

local function rods(a, b, gap, nx, ny, nz, label)
	check(collide.capsuleCapsule, a, b, gap, nx, ny, nz, label)
	check(collide.capsuleCapsule, b, a, gap, -nx, -ny, -nz, label)
end

rounded("both visible rod meshes lie on their contact surfaces", function()
	for _, kind in ipairs { "stake", "baton" } do
		local b = body.new(kind)
		local points = tw.wood.piece(kind).mesh.positions
		for j = 1, #points, 3 do
			local gap = tw.piece.rodDistance(b, points[j], points[j+1], points[j+2])
			expect.near(gap, 0, 1e-10)
		end
	end
end)

rounded("opposing lips share one point and coaxial faces share one patch", function()
	local a, b = body.new("baton", "a"), body.new("baton", "b")
	body.setPose(a, 0, 0, baton.length)
	rods(a, b, 0, 0, 0, 1)
	expect.eq(C.n, b.rimN, "one disk of support")
	-- Put each rod's extreme point on the same horizontal plane at
	-- the origin. The separated version must keep the same normal.
	local function lip(rod, angle, heading, sign, gap)
		local s, c = math.sin(angle), math.cos(angle)
		local u, v = math.cos(heading), math.sin(heading)
		local across = sign * (rod.ec*s - rod.rc*c)
		local up = sign * (rod.ec*c + rod.rc*s + rod.rim)
		body.setPose(rod, across*u, across*v, up+gap, 1+c, -s*v, s*u, 0)
	end
	for _, other in ipairs { b, body.new("stake") } do
		for i = 1, 19 do
			for _, gap in ipairs(gaps) do
				lip(a, i*0.06, 0, 1, gap)
				lip(other, 1.4-i*0.06, i*0.47, -1, 0)
				rods(a, other, gap, 0, 0, 1)
				-- Count the deepest contact only. Additional points on
				-- a nearly level rim can be inside the speculative band.
				local n = 0
				for k = 1, C.n do if C.sep[k] <= gap+1e-7 then n=n+1 end end
				expect.eq(n, 1, "repeated lip at angle " .. i)
			end
		end
	end
end)

rounded("the broad phase encloses the eased edge at the configured height", function()
	for _, h in ipairs { pin.length, pin.length + 0.04 } do
		world.tune.stakeHeight = h
		local p = world.new {}.byId.stake1
		expect.truthy(p.static)
		local reach = math.sqrt((h / 2 - pin.rim)^2 + (pin.r - pin.rim)^2) + pin.rim
		expect.truthy(p.radius >= reach - 1e-9, "rim outside bounding sphere")
		local b = body.new("kubb")
		body.setPose(b, p.x, p.y, h + b.hz)
		check(collide.capsuleBox, p, b, 0, 0, 0, -1, " at height " .. h)
	end
end)

rounded("the flat part of a Kubb or King can overlap just the outer millimetre of the pin top", function()
	local p = world.new {}.byId.stake1
	for _, kind in ipairs { "kubb", "king" } do
		local b, k = body.new(kind), tw.piece.kinds[kind]
		local x = p.x + (pin.r - pin.rim) + (k.hx - k.endRadius) - 0.001
		for _, gap in ipairs(gaps) do
			body.setPose(b, x, p.y, world.tune.stakeHeight + k.hz + gap)
			check(collide.capsuleBox, p, b, gap, 0, 0, -1)
		end
	end
end)

rounded("an upright baton covers the smaller disk", function()
	local p, b = world.new {}.byId.stake1, body.new("baton")
	for _, gap in ipairs(gaps) do
		body.setPose(b, p.x, p.y, world.tune.stakeHeight + baton.length / 2 + gap)
		rods(b, p, gap, 0, 0, 1)
	end
end)

rounded("centered drop onto a pin has no sideways kick or deadline", function()
	for _, heading in ipairs { 0, 22.5, 39, 90 } do
		local w = world.new { surface="grass", ground=tw.ground.build(0) }
		local p = w.byId.stake1
		local a = math.rad(heading)
		local qw,qx,qy,qz = tw.quat.fromAxisAngle(-math.sin(a), math.cos(a), 0, math.pi/2)
		local z = world.tune.stakeHeight + baton.r
		local b = world.launch(w,"baton","test",p.x,p.y,z+0.025,qw,qx,qy,qz,0,0,-1.5,0,0,0)
		while not world.completion(w) do world.step(w) end
		expect.eq(world.completion(w),"rest")
		expect.truthy(p.touched and not p.awake)
		expect.near(b.x,p.x,1e-7)
		expect.near(b.y,p.y,1e-7)
		expect.near(b.z,z,world.tune.slop)
	end
end)

for _, offset in ipairs { 0, 0.005 } do
	rounded("a level shaft across the pin top at offset " .. offset, function()
		local p, b = world.new {}.byId.stake1, body.new("baton")
		for _, deg in ipairs { 0, 22.5, 39, 90, 142, 257 } do
			local x, y = math.cos(math.rad(deg)), math.sin(math.rad(deg))
			for _, gap in ipairs(gaps) do
				body.setPose(b, p.x - y * offset, p.y + x * offset, world.tune.stakeHeight + baton.r + gap,
					tw.quat.fromAxisAngle(-y, x, 0, math.pi / 2))
				rods(b, p, gap, 0, 0, 1, " at " .. deg .. " degrees, offset " .. offset)
			end
		end
	end)
end

for _, kind in ipairs { "stake", "baton" } do
	rounded("perpendicular shafts meet near the ends of a baton and a " .. kind, function()
		local a = body.new("baton", "a")
		local b = kind == "stake" and world.new {}.byId.stake1 or body.new("baton", "b")
		local k = tw.piece.kinds[kind]
		if kind == "baton" then body.setPose(b, 0, 0, k.length / 2) end
		-- The crossing lies 2 mm inside each straight shaft, beyond the
		-- segment that would support a hemispherical cap.
		local x = b.x - (baton.length / 2 - baton.rim - 0.002)
		local z = b.z + (k.length / 2 - k.rim - 0.002)
		for _, gap in ipairs(gaps) do
			body.setPose(a, x, b.y + baton.r + k.r + gap, z, tw.quat.fromAxisAngle(0, 1, 0, math.pi / 2))
			rods(a, b, gap, 0, 1, 0)
		end
	end)
end
