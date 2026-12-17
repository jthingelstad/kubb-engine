-- Distinct corner arrivals in one nominal substep of a spinning drill.
-- Compare just the impact tick on uniform turf with a finely resolved
-- reference. Neither the release planner nor the final rest is a target.
import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local W,B,Q = tw.world,tw.body,tw.quat
local t = W.tune

local function trial(name,run)
	test("ground arrivals: "..name,function()
		local saved,rounded = {},B.tune.rounded
		for k,v in pairs{islands=8,dt=1/240,islandSub=0,contactIterations=32,groundSub=1,groundSplit=1,
				freeTurn=1,groundDisk=1,coupledDig=1,contactOnPressure=1,contactFrame=1,
				supportPatch=1,supportDrag=1,releaseDig=1} do
			saved[k],t[k] = t[k],v
		end
		B.tune.rounded = 1
		local ok,err = pcall(run)
		for k,v in pairs(saved) do t[k] = v end
		B.tune.rounded = rounded
		if not ok then error(err,0) end
	end)
end

local function impact(heading,roll,spin,gap,others)
	local s = {}
	for k,v in pairs(W.surfaces.grass) do s[k] = v end
	s.texture, s.impactStiffness = nil, nil -- rigid timing reference
	local w = W.new{surface=s,ground=false,stakes=false}
	local function spawn(x,id,height)
		local b = W.addBody(w,"kubb",id)
		local qw,qx,qy,qz = Q.fromAxisAngle(1,0,0,math.rad(-127))
		local a,c,d,e = Q.fromAxisAngle(0,0,1,heading)
		B.setPose(b,x,4,0,Q.mul(a,c,d,e,Q.mul(qw,qx,qy,qz,Q.fromAxisAngle(0,0,1,math.rad(roll)))))
		b.z = -B.lowestZ(b)+height
		b.wx,b.wy,b.wz = spin*b.r13,spin*b.r23,spin*b.r33
		b.vx,b.vy,b.vz = -3.5*math.sin(heading),3.5*math.cos(heading),-5.57
		W.wake(b)
		return b
	end
	for i,height in ipairs(others or {}) do spawn(-i,"distant"..i,height) end
	local b = spawn(0,"k",gap)
	local energy = W.energy(w)
	local events = {}
	w.onGround = function(time,body,n)
		if body == b then events[#events+1] = {time=time,n=n} end
	end
	W.step(w)
	expect.near(w.time,t.dt,1e-12)
	expect.eq(w.steps,1)
	expect.truthy(W.energy(w)<energy)
	expect.eq(#events,2)
	return w.runs,b.r13*b.wx+b.r23*b.wy+b.r33*b.wz,events
end

trial("the leading corner changes the second one's approach",function()
	-- Both would cross the plane before 1/1920 s in free flight.
	t.groundSplit,t.islands = 0,512
	local _,reference,ref = impact(0,-.8,25,.0014)
	expect.truthy(ref[1].time<ref[2].time)
	t.groundSplit,t.islands = 1,8
	local _,original = impact(0,-.8,25,.0014)
	for _,sign in ipairs{-1,1} do
		for _,heading in ipairs{0,math.pi/8,math.pi} do
			local runs,omega,p = impact(heading,-.8*sign,25*sign,.0014)
			expect.truthy(p[1].time<p[2].time)
			expect.eq(runs,9)
			expect.near(omega*sign,original,1e-9)
			expect.near(omega*sign,reference,.5)
			for i=1,2 do expect.near(p[i].n,ref[i].n,.01) end
		end
	end
end)

trial("separate contacts before the second corner loads",function()
	-- With only 0.3 degrees of roll, cutting halfway between the
	-- predicted times can admit the trailing corner in the first solve.
	-- Compare the signed spin with a resolved landing at the same heading.
	for _,heading in ipairs{0,math.pi/8,math.pi} do
		t.groundSplit,t.islands = 0,512
		local _,ref = impact(heading,-.3,25,.0014)
		t.groundSplit,t.islands = 1,8
		local _,omega,p = impact(heading,-.3,25,.0014)
		expect.truthy(p[1].time<p[2].time)
		expect.near(omega,ref,.5)
	end
end)

trial("a simultaneous edge keeps equal loads and zero twist",function()
	for _,heading in ipairs{0,math.pi/8,math.pi} do
		local runs,omega,p = impact(heading,0,0,.0014)
		expect.eq(runs,8)
		expect.eq(p[1].time,p[2].time)
		expect.near(p[1].n,p[2].n,1e-9)
		expect.near(omega,0,1e-9)
	end
end)

trial("distant landings do not share a contact time",function()
	local _,alone,original = impact(0,-.8,25,.001)
	for _,others in ipairs{{.0005},{.0007,.0005},{.0005,.0007}} do
		local runs,omega,events = impact(0,-.8,25,.001,others)
		expect.eq(runs,7+2*(1+#others))
		expect.near(omega,alone,1e-9)
		for i,hit in ipairs(events) do
			expect.near(hit.time,original[i].time,1e-12)
			expect.near(hit.n,original[i].n,1e-9)
		end
	end
end)
