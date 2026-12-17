-- A ruling can put a standing piece back through fallen wood. The nearest
-- exit for an embedded point need not separate the two whole pieces.
import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local body, piece, collide, C = tw.body, tw.piece, tw.collide, tw.collide.C
local function rounded(name, fn)
	test("rounded penetration: " .. name, function()
		local old, recover = body.tune.rounded, body.tune.recoverContact
		body.tune.rounded, body.tune.recoverContact = 1, 1
		collide.reset()
		local ok, err = pcall(fn)
		collide.reset()
		body.tune.rounded, body.tune.recoverContact = old, recover
		if not ok then error(err, 0) end
	end)
end

local function distance(b, x, y, z)
	x, y, z = x-b.x, y-b.y, z-b.z
	return piece.distance(b, b.r11*x+b.r21*y+b.r31*z, b.r12*x+b.r22*y+b.r32*z, b.r13*x+b.r23*y+b.r33*z)
end

-- P is on A. The point on B must be reachable by moving P along the
-- separating normal. Both must lie on the wood, down to the ring sagitta.
local function check(a, b, depth, tolerance)
	local first = {}
	for _, order in ipairs { 1, -1 } do
		collide.reset()
		collide.boxBox(a, b, 0.0005)
		expect.truthy(C.n > 0 and C.n <= 4)
		if order == -1 then expect.eq(C.n, #first) end
		expect.near(-C.sep[1], depth, tolerance)
		for i = 1, C.n do
			local x, y, z = C.px[i], C.py[i], C.pz[i]
			local u, v, w, d = C.nx[i], C.ny[i], C.nz[i], C.sep[i]
			expect.near(u*u+v*v+w*w, 1, 1e-9)
			expect.truthy((a.x-b.x)*u+(a.y-b.y)*v+(a.z-b.z)*w > 0, "separate the centers")
			expect.near(distance(a,x,y,z), 0, 0.00004, "point on A")
			expect.near(distance(b,x-d*u,y-d*v,z-d*w), 0, 0.00004, "point on B")
			if order == 1 then
				first[i] = { x-d*u, y-d*v, z-d*w, -u, -v, -w, d }
			else
				for j, value in ipairs { x, y, z, u, v, w, d } do
					expect.near(value, first[i][j], 1e-9, "same witnesses in reverse order")
				end
			end
		end
		a, b = b, a
	end
end

rounded("overlapping broad faces cannot exit sideways or into each other", function()
	local a, b = body.new("kubb", "a"), body.new("kubb", "b")
	body.setPose(b, 0, 0, b.hz)
	for _, x in ipairs { 0.060, 0.001 } do
		body.setPose(a, x, 0, a.hz)
		check(a, b, 2*a.hx-x, 1e-9)
	end
	body.setPose(b, 0, 0, b.hx, tw.quat.fromAxisAngle(1,0,0,math.pi/2))
	body.setPose(a, 0.020, 0, a.hz)
	check(a, b, 2*a.hx-a.x, 1e-9)
end)

rounded("a restored Kubb through a tilted neighbor has two real contact surfaces", function()
	local a, b = body.new("kubb", "b1"), body.new("kubb", "a3")
	body.setPose(a, 0.000359532, 0.003032297, 0.075082339, -0.810204364, -0.000462260, 0.001006032, -0.586146451)
	body.setPose(b, 0, 0, 0.040188757, 0.673326526, 0.722607863, -0.114165127, -0.106937312)
	check(a, b, 0.0696, 0.0001)
end)

rounded("shallow contacts and real gaps keep their sign", function()
	local a, b = body.new("kubb", "a"), body.new("kubb", "b")
	body.setPose(b, 0, 0, b.hz)
	for _, gap in ipairs { -0.001, 0.001 } do
		body.setPose(a, 2*a.hx + gap, 0, a.hz)
		body.tune.recoverContact = 0
		collide.reset()
		collide.boxBox(a, b, 0.002)
		local old = {}
		for _, key in ipairs { "feat", "px", "py", "pz", "nx", "ny", "nz", "sep" } do
			old[key] = { table.unpack(C[key], 1, C.n) }
		end
		body.tune.recoverContact = 1
		collide.reset()
		collide.boxBox(a, b, 0.002)
		expect.eq(C.n, 4)
		for i = 1, C.n do
			expect.near(C.sep[i], gap, 1e-9)
			expect.near(C.nx[i], 1, 1e-9)
			for key, values in pairs(old) do expect.eq(C[key][i], values[i], key) end
		end
	end
	-- The enclosing squares overlap on both axes. The rounded corners
	-- are nevertheless one millimetre apart on their common diagonal.
	local d = 2*(a.hx-a.sideRadius) + (2*a.sideRadius+0.001)/math.sqrt(2)
	body.setPose(a, d, d, a.hz)
	collide.reset()
	collide.boxBox(a, b, 0.0005)
	expect.eq(C.n, 0)
end)
