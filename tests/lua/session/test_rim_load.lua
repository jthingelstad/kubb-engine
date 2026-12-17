-- The tip is sliding, with one point in contact. Its friction is mu
-- times the ground impulse. Both act at the same lever, so the normal
-- impulse that stops the approach has a closed-form solution.
import "session/api"
tw.web.session.useTune("pointer")
local W,B,Q,C = tw.world,tw.body,tw.quat,tw.collide
local t = W.tune

local function drop(yaw,gain)
	local c,s = math.cos(yaw), math.sin(yaw)
	local sand = {}
	for k,v in pairs(W.surfaces.sand) do sand[k] = v end
	sand.texture,sand.dig,sand.bite,sand.roll,sand.e = nil,0,0,0,0
	local w = W.new{surface=sand,ground=false,stakes=false}
	local b = W.addBody(w,"baton","rod")
	local a,x,y,z = Q.fromAxisAngle(0,0,1,yaw)
	B.setPose(b,0,4,0,Q.mul(a,x,y,z,Q.fromAxisAngle(1,0,0,math.rad(135))))
	b.z = -B.lowestZ(b)
	local speed,spin = 8.9,-8.36
	b.vx,b.vy,b.vz = -s*speed,c*speed,-3.24
	b.wx,b.wy = c*spin,s*spin
	W.wake(b)
	C.reset()
	C.groundCapsule(b,1e-8)
	expect.eq(C.C.n,1)
	-- Forward and vertical components of the arm, both negative.
	local r = (C.C.py[1]-b.y)*c-(C.C.px[1]-b.x)*s
	local h = C.C.pz[1]-b.z
	local approach = -(b.vz-t.g*t.dt+spin*r)
	local kn = b.im+r*r*b.iIx
	local cross = r*h*b.iIx
	-- Span the point where friction lifts the tip just as strongly
	-- as the normal reaction. Alternating full updates can cycle here.
	sand.mu = gain*kn/cross
	local normal = approach/(kn+sand.mu*cross)
	local energy = W.energy(w)
	W.step(w)
	local turn = c*b.wx+s*b.wy
	expect.truthy(c*b.vy-s*b.vx-turn*h>0,"still sliding")
	expect.near(b.groundImpulse,normal,1e-4,"ground reaction")
	expect.near(b.vz+turn*r,0,.001,"normal velocity at the contact")
	expect.truthy(B.lowestZ(b)>-1e-4)
	expect.truthy(W.energy(w)<energy)
end

test("a sliding rim carries its normal load through strong friction",function()
	local saved,rounded = {},B.tune.rounded
	for k,v in pairs{islands=0,dt=1/1920,contactIterations=32,pairDisk=1,
			contactFrame=1,contactOnPressure=1,freeTurn=1} do
		saved[k],t[k] = t[k],v
	end
	B.tune.rounded = 1
	local ok,err = pcall(function()
		for _,gain in ipairs{.99,1,1.01,1.6} do
			for _,yaw in ipairs{0,math.pi/8,math.pi} do drop(yaw,gain) end
		end
	end)
	for k,v in pairs(saved) do t[k] = v end
	B.tune.rounded = rounded
	if not ok then error(err,0) end
end)
