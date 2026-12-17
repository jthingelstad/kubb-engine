-- A normal reaction, friction and the couple from a corner digging into
-- turf all act during the same impact. Check the result in that frame.
import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local W,B,Q,C = tw.world,tw.body,tw.quat,tw.collide.C
local t = W.tune

local function trial(name, run)
	test("coupled dig: "..name, function()
		local saved,rounded = {},B.tune.rounded
		-- One impact substep. Disable free precession so the angular
		-- momentum change measures the applied impulses alone.
		for k,v in pairs{islands=0,dt=1/1920,gyro=false,coupledDig=1,groundDisk=1,
				contactOnPressure=1,contactFrame=1,supportPatch=1,supportDrag=1} do
			saved[k],t[k] = t[k],v
		end
		B.tune.rounded = 1
		local ok,err = pcall(run)
		for k,v in pairs(saved) do t[k] = v end
		B.tune.rounded = rounded
		if not ok then error(err,0) end
	end)
end

local function impact(mu, spin, approach, lever, dig, edge)
	-- Uniform turf with no blade drag or extra bite. The nose points
	-- down 35 degrees, rotated to put a single corner on the plane.
	local s = {}
	for k,v in pairs(W.surfaces.grass) do s[k]=v end
	s.texture,s.mu,s.bite,s.dig = nil,mu,0,dig or s.dig
	local w = W.new{surface=s,ground=false,stakes=false}
	local b = W.addBody(w,"kubb","k")
	local qw,qx,qy,qz = Q.fromAxisAngle(1,0,0,math.rad(-125))
	B.setPose(b,0,4,0,Q.mul(qw,qx,qy,qz,Q.fromAxisAngle(0,0,1,edge and 0 or math.rad(25))))
	b.z = -B.lowestZ(b)
	tw.collide.reset()
	tw.collide.groundBox(b,1e-8)
	expect.eq(C.n,edge and 2 or 1)
	local x,y,z = C.px[1]-b.x,C.py[1]-b.y,C.pz[1]-b.z
	local k,other = C.slot[1],C.slot[2]
	local u,v,h = b.r13,b.r23,b.r33
	local wx,wy,wz = spin*u+1,spin*v,spin*h
	b.wx,b.wy,b.wz = wx,wy,wz
	b.vy,b.vz = 4,approach+t.g*t.dt-wx*y+wy*x
	b.dig = lever or 0
	W.wake(b)
	local energy = W.energy(w)
	W.step(w)
	expect.truthy(W.energy(w)<=energy+1e-10)
	local n,p,q = b.gN[k],b.gT1[k],b.gT2[k]
	if edge then
		-- In this symmetric case, the two feet carry equal loads and
		-- the combined reaction acts through the middle of the edge.
		expect.near(n,b.gN[other],1e-9)
		x,n,p,q = 0,n+b.gN[other],p+b.gT1[other],q+b.gT2[other]
	end
	expect.near(n,b.groundImpulse,1e-12)
	local vn = b.vz+b.wx*y-b.wy*x
	local sx,sy = b.vx+b.wy*z-b.wz*y,b.vy+b.wz*x-b.wx*z
	local slip = math.sqrt(sx*sx+sy*sy)
	-- Subtract r x J from the angular momentum change in the initial
	-- frame. Only the turf couple should remain. Its two components are
	-- bounded by the *final* pressure, even if the contact unloaded.
	local dx,dy,dz = b.wx-wx,b.wy-wy,b.wz-wz
	local r = (dx*u+dy*v+dz*h)*(b.Iz-b.Ix)
	local tx,ty,tz = b.Ix*dx+r*u-y*n+z*q,b.Ix*dy+r*v-z*p+x*n,b.Ix*dz+r*h-x*q+y*p
	local axial = tx*u+ty*v+tz*h
	local transverse = math.sqrt(math.max(0,tx*tx+ty*ty+tz*tz-axial*axial))
	local limit = n*math.max(lever or 0,s.digLever*math.min(1,b.gDig[k]))
	expect.truthy(transverse<=limit+1e-10)
	expect.truthy(math.abs(axial)<=limit*t.kubbSpinHold+1e-10)
	expect.truthy(tx*b.wx+ty*b.wy+tz*b.wz<=1e-10)
	if approach>0 then
		expect.eq(n,0)
		expect.near(vn,approach,1e-10)
		return
	end
	expect.truthy(n>0 and limit>0 and transverse>0)
	local target = approach < -t.restitutionSpeed and -approach*s.e*math.max(0,1-b.gDig[k]) or 0
	expect.near(vn,target,0.001,"normal speed after dig")
	local cap = mu*(1+b.gDig[k])*n
	return n,slip,math.sqrt(p*p+q*q),cap,sx*p+sy*q
end

trial("a sticking corner stays stuck through rebound",function()
	for _,spin in ipairs{-25,25,47} do
		local _,slip,friction,cap = impact(0.7,spin,-6)
		expect.truthy(friction<cap)
		expect.near(slip,0,0.001)
	end
end)

trial("the torque bound applies to the combined pressure along an edge",function()
	local _,slip = impact(0.7,0,-6,0,1,true)
	expect.near(slip,0,0.001)
end)

trial("a completely plugged nose still solves for zero rebound",function()
	local _,slip = impact(0.7,25,-6,0,1.5)
	expect.near(slip,0,0.001)
end)

trial("a sliding corner spends its friction limit against the slip",function()
	for _,spin in ipairs{-25,25,47} do
		local _,slip,friction,cap,work = impact(0.05,spin,-6)
		expect.truthy(slip>1)
		expect.near(friction,cap,1e-10)
		expect.near(work,-friction*slip,1e-8)
	end
end)

trial("an existing plug cannot brake a separating or unloaded corner",function()
	local n = impact(0.7,25,-0.001,0.005)
	expect.truthy(n<0.001)
	impact(0.7,25,2,0.005)
end)
