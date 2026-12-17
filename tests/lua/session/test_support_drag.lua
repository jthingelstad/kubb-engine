-- Isolate the optional material effects from ordinary sliding friction,
-- restitution and dig. The production solver still determines the pressure.
import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local W,B,Q = tw.world,tw.body,tw.quat
local t = W.tune

local function trial(name, run)
	test("ground support: "..name, function()
		local saved,rounded = {},B.tune.rounded
		for k,v in pairs{supportDrag=1,contactOnPressure=1,groundDisk=1,supportPatch=1,
				contactFrame=1,freeTurn=1,seatHistory=1,seatHold=1,islands=0} do
			saved[k],t[k] = t[k],v
		end
		B.tune.rounded = 1
		local ok,err = pcall(run)
		for k,v in pairs(saved) do t[k] = v end
		B.tune.rounded = rounded
		if not ok then error(err,0) end
	end)
end

local function pitch(tex)
	local s = {mu=0,e=0,dig=0,digSpeed=0.3,digRamp=1,digLever=0,digTime=0.1,
		bite=0,biteTime=0.05,roll=0,seat=0,seatMu=0.6,
		texture={cell=0.25,muVar=0,eVar=0,digVar=0,bump=0,bumpSpeed=1e9,
			drag=0,grip=0,gripSpeed=0}}
	for k,v in pairs(tex) do s.texture[k]=v end
	return W.new{surface=s,ground=false,stakes=false}
end

local function step(kind, elevation, tex, motion)
	local w = pitch(tex)
	local b = W.addBody(w,kind,"k")
	B.setPose(b,0,4,0,Q.fromAxisAngle(0,1,0,math.rad(90-elevation)))
	local height = -B.lowestZ(b)
	b.z = height+(motion.gap or 0)
	b.vx,b.vy,b.vz = motion.vx or 0,motion.vy or 0,motion.vz or 0
	b.wx,b.wz = motion.wx or 0,motion.wz or 0
	W.wake(b)
	W.step(w)
	return b,w,height
end

local function load(b)
	return math.min(1,b.groundImpulse/(b.m*t.g*t.dt))
end

trial("the side bears a continuous fraction of the load at contact",function()
	for _,kind in ipairs{"kubb","king","baton"} do
		for _,deg in ipairs{0,30.101,30.103,-45,45,59.99,60.01,90} do
			local a = step(kind,deg,{},{vx=2})
			local b,_,h = step(kind,deg,{drag=2.5},{vx=2})
			expect.truthy(b.groundImpulse>0)
			local side = math.cos(math.rad(deg))^2
			local slip = a.vx-h*a.wy
			expect.near(b.vx,a.vx-slip*2.5*load(b)*side*t.dt,1e-10,kind.." at "..deg)
			-- A backward drag below the centre turns the wood forward.
			-- Check its full moment, including the tiny holds near upright.
			local _,la = B.angularMomentum(a)
			local _,lb = B.angularMomentum(b)
			expect.near(lb-la,-h*b.m*(b.vx-a.vx),1e-10)
		end
	end
end)

trial("spin in place still feels the turf, a speculative corner does not",function()
	local b = step("kubb",0,{drag=2.5},{wz=20})
	expect.truthy(load(b)>0)
	expect.truthy(b.wz>0 and b.wz<20)
	local high,w = step("kubb",0,{drag=2.5},{vx=2,wz=20,gap=0.001})
	expect.truthy(w.contacts>0)
	expect.eq(high.groundImpulse,0)
	expect.near(high.vx,2,1e-10)
	expect.near(high.wz,20,1e-9)
end)

trial("even an extreme rate cannot add energy to combined slip and spin",function()
	for _,kind in ipairs{"kubb","king","baton"} do
		for _,deg in ipairs{0,30,70} do
			local motion = {vx=2,vy=-1,vz=-1,wx=4,wz=20}
			local a = step(kind,deg,{},motion)
			local b = step(kind,deg,{drag=1e6},motion)
			expect.truthy(b.groundImpulse>0 and B.kinetic(b)<B.kinetic(a),kind.." at "..deg)
		end
	end
end)

trial("rocking resistance dissipates energy without vertical torque",function()
	-- Reducing only wx,wy on this tilted body transfers energy from a
	-- fictitious vertical torque. Compare the same impact without the hold.
	local spin = {wx=4,wz=20}
	local a = step("kubb",61,{},spin)
	local b = step("kubb",61,{hold=6},spin)
	local _,_,la = B.angularMomentum(a)
	local _,_,lb = B.angularMomentum(b)
	expect.near(lb,la,1e-10)
	expect.truthy(B.kinetic(b)<B.kinetic(a))
	expect.near(b.wx,a.wx*(1-6*load(b)*math.sin(math.rad(61))^2*t.dt),1e-10)
end)

trial("snow ploughs against the actual slipping supports",function()
	for _,deg in ipairs{45,70,90} do
		local b = step("kubb",deg,{footMu=0.3,footSpeed=0.3},{vy=2})
		local jx,jy = 0,0
		for k=1,#b.gN do
			jx,jy = jx+b.gT1[k],jy+b.gT2[k]
			local cap = 0.3*math.sin(math.rad(deg))^2*b.gN[k]
			expect.truthy(math.sqrt(b.gT1[k]^2+b.gT2[k]^2)<=cap+1e-10)
		end
		expect.truthy(jy<0)
		expect.near(jx,b.m*b.vx,1e-10)
		expect.near(jy,b.m*(b.vy-2),1e-10)
	end
end)

trial("only planted ends have seat grip and neither gets side drag",function()
	for _,q in ipairs{0,1} do
		for _,planted in ipairs{false,true} do
			local w = pitch{drag=2.5}
			local p = {kind="kubb",id="k",x=0,y=4,qw=q,qx=1-q,qy=0,qz=0}
			if not planted then p.seatAnchor=false end
			local b = W.addPiece(w,p)
			b.vx = 0.75
			W.wake(b)
			W.step(w)
			expect.eq(b.seated,planted)
			local jx = 0
			for k=1,#b.gN do jx=jx+b.gT1[k] end
			if planted then expect.truthy(jx<0) else expect.eq(jx,0) end
			expect.near(jx,b.m*(b.vx-0.75),1e-10)
		end
	end
end)
