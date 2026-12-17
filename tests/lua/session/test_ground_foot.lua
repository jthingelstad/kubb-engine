local function development()
	-- Keep the offline profile separate from the shared session suite.
	local env = setmetatable({tw={}}, {__index=_G})
	env._G = env
	local loaded = {}
	function env.import(name)
		if loaded[name] then return end
		loaded[name] = true
		return assert(loadfile(name..".lua","t",env))()
	end
	env.import "session/api"
	env.tw.web.session.useTune("pointer")
	env.import "tools/development-profile"
	return env.tw
end
local E = development()
local B,W,Q = E.body,E.world,E.quat
local C = E.collide.C

test("rounded feet keep every support on its own arc and the lowest within a micron",function()
	for _,kind in ipairs{"kubb","king"} do
		local b = B.new(kind)
		for _,angle in ipairs{0,1e-11,0.00008,0.00017,0.003,0.05,0.3,1.57,math.pi/2,math.pi-0.002,math.pi} do
			for j=0,15 do
				local phi = j*math.pi/8
				B.setPose(b,0,0,0,Q.fromAxisAngle(math.cos(phi),math.sin(phi),0,angle))
				b.z = -B.lowestZ(b)
				E.collide.reset()
				E.collide.groundBox(b,0.002)
				local lowest = math.huge
				for i=1,C.n do
					local x,y,z = C.px[i]-b.x,C.py[i]-b.y,C.pz[i]-b.z
					local u = x*b.r11+y*b.r21+z*b.r31
					local v = x*b.r12+y*b.r22+z*b.r32
					local w = x*b.r13+y*b.r23+z*b.r33
					local k = C.slot[i]
					expect.truthy(u*E.collide.SX[k]>=b.hx-b.sideRadius-1e-12)
					expect.truthy(v*E.collide.SY[k]>=b.hy-b.sideRadius-1e-12)
					expect.near(E.piece.distance(b,u,v,w),0,1e-12)
					expect.near(C.sep[i],C.pz[i],1e-12)
					lowest = math.min(lowest,C.sep[i])
				end
				local xy = math.sqrt(b.r31*b.r31+b.r32*b.r32)
				expect.near(lowest,0,xy*b.sideRadius<1e-6 and 1e-6 or 1e-12)
			end
		end
	end
end)

-- Landing while moving sideways loads the forward edge. A tilt
-- below one picometre across the foot used to shift the whole
-- patch 4.5 mm and let the unloaded heel launch a second bounce.
local function drop(side,angle,speed)
	local w = W.new{surface="grass",ground=E.ground.build(0),stakes=false,side=side}
	local u,x,y,z = E.frame.quat(side,Q.fromAxisAngle(0,1,0,angle))
	local sign = side=="A" and 1 or -1
	local b = W.launch(w,"kubb","p",0,4,B.kinds.kubb.hz,u,x,y,z,sign*speed,0,-1,0,0,0)
	local initial = W.energy(w)
	w.onContact=function(_,_,peer,_,net)
		if not peer then expect.truthy(net>0) end
	end
	W.step(w)
	expect.truthy(b.groundImpulse>0 and W.energy(w)<initial)
	local v = {b.vx*sign,b.vy*sign,b.vz,b.wx*sign,b.wy*sign,b.wz}
	W.run(w)
	expect.eq(W.completion(w),"rest")
	return v
end

test("microscopic tilt preserves a sliding foot's response in both pitch frames",function()
	local dt,islands = W.tune.dt,W.tune.islands
	W.tune.dt,W.tune.islands = 1/1920,0
	for _,speed in ipairs{0.5,2} do
		local baseline = drop("A",0,speed)
		for _,side in ipairs{"A","B"} do
			-- Across 1e-8 radians the dig can round to zero. Check both
			-- sides of the transition as well as a sub-picometre tilt.
			for _,angle in ipairs{-1.1e-8,-1e-8,-1e-11,0,1e-11,1e-8,1.1e-8} do
				local tol = math.abs(angle)>1e-11 and 5e-5 or 1e-6
				for i,v in ipairs(drop(side,angle,speed)) do expect.near(v,baseline[i],tol) end
			end
		end
	end
	W.tune.dt,W.tune.islands = dt,islands
end)

test("missing or disabled stiffness keeps the hard plane",function()
	local v
	for _,k in ipairs{false,0,-1} do
		local s = {}
		for key,value in pairs(W.surfaces.grass) do s[key]=value end
		s.impactStiffness,s.texture = k or nil,nil
		local w = W.new{surface=s,ground=false,stakes=false}
		local b = W.launch(w,"kubb","p",0,4,B.kinds.kubb.hz,1,0,0,0,0,0,-1,0,0,0)
		local loaded = 0
		w.onContact=function(_,_,_,_,net) if net>0 then loaded=loaded+1 end end
		W.step(w)
		expect.eq(loaded,4)
		if v then expect.near(b.vz,v,1e-12) end
		v = b.vz
	end
	for name,s in pairs(W.surfaces) do
		if name~="grass" then expect.eq(s.impactStiffness,nil) end
	end
end)

-- A controlled throw on the same patch, through the second load.
-- Refine only from the last free tick to avoid a different approach.
local function landing(side,mark,scale,cut)
	local w = W.new{scene="day",surface="grass",side=side,stakes=false,
		ground=E.web.session.groundFor(7300,"day","grass")}
	local l = E.drill.body(1,1,mark*E.plan.tune.spinPerStep,{},47)
	local b = W.launchDrill(w,"k",0.97,0,0,47,5.96,43,0,l.spin,0,0)
	local loads = {}
	w.onContact = function(at,a,other,_,net)
		if not other and a==b and net>0 then
			local p = loads[#loads]
			if not p or at~=p.at then
				p = {at=at}
				loads[#loads+1] = p
			end
			p[#p+1] = net
		end
	end
	local dt = W.tune.dt
	while not w.firstContact do
		if cut and w.steps==cut then W.tune.dt = dt/scale end
		W.step(w)
		if not cut and w.firstContact then cut=w.steps-1 end
		assert(w.time<2)
	end
	while w.steps<cut+7*scale do W.step(w) end
	W.tune.dt = dt
	return b,loads,cut
end

test("finite loading shares a near edge and resolves a separate corner",function()
	for _,side in ipairs{"A","B"} do
		for _,mark in ipairs{0,-0.001,0.001,1} do
			local a,loads,tick = landing(side,mark,1)
			local b,fine = landing(side,mark,16,tick)
			for _,patch in ipairs{loads,fine} do
				expect.eq(#patch[1],mark==1 and 1 or 2)
				if mark==0 then expect.eq(#patch[2],2) end
			end
			-- Same physical sample 25-29 ms after first contact. Before
			-- sharing the second load, lateral error exceeded 0.4 m/s.
			expect.near(a.vx,b.vx,0.05)
			for _,k in ipairs{"wx","wy","wz"} do expect.near(a[k],b[k],1) end
		end
	end
end)
