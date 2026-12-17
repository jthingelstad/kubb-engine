-- The centered 1.8 m practice throw. A 10 mm gap keeps the second
-- Kubb clear through the first impulse. Compare with the same front
-- piece in isolation, without requiring a particular number to fall.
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

local engine = development()
local T,W,B = engine.web.throw,engine.world,engine.body
local x,y = 1.32,4.15

test("the offline pieces use their core masses and matching air drag",function()
	for kind,mass in pairs{kubb=0.400,baton=0.250,king=1.200} do
		expect.eq(B.new(kind,kind).m,mass,kind)
		if kind~="king" then
			expect.eq(engine.flight.tune.dragK[kind],engine.tune.faithfulplan.dragFor(kind),kind.." drag")
		end
	end
end)

-- The rounded baton is a disk swept along its axis and by a ball.
-- Project it onto the front Kubb's own face normal after a late push.
-- The solver cannot press on the block from across an open gap.
local function faceGap(b,k)
	local dx,dy,dz = k.r12,k.r22,k.r32
	local distance = (k.x-b.x)*dx + (k.y-b.y)*dy + (k.z-b.z)*dz
	local dot = b.r13*dx + b.r23*dy + b.r33*dz
	local span = b.ec*math.abs(dot) + b.rc*math.sqrt(math.max(0,1-dot*dot)) + b.rim
	return math.abs(distance) - k.hy - span
end

-- Let the same baton fly through the empty target. The reported impact
-- pose is already moving under the impulse, so it cannot tell us where
-- the leading end would have crossed the intended strike point.
local function checkFlight(p,L,line)
	local w = W.new{stakes=false}
	local b = W.launchBaton(w,x,line,L.swivel,L.loft,L.speed,L.tumble,L.tilt,"b",p.handZ,p.handFwd,L.tip)
	local half = b.ec+b.rim
	local t,range,z
	repeat
		t,range,z = w.time,b.y+half*b.r23,b.z+half*b.r33
		W.step(w)
		expect.truthy(not w.firstContact,"baton landed short")
	until w.time>=p.touchT
	local f = (p.touchT-t)/(w.time-t)
	expect.near(range+f*(b.y+half*b.r23-range),y-B.kinds.kubb.hy,0.0005,"near face")
	expect.near(z+f*(b.z+half*b.r33-z),p.aimZ,0.0005,"height at near face")
end

local function impact(side,arc,count,distance)
	local line = y-(distance or 1.8)
	local pieces,targets = {},{}
	for i=1,count do
		targets[i] = "k"..i
		pieces[i] = {id=targets[i],kind="kubb",role="field",half=side=="A" and "B" or "A",
			x=x,y=y+0.080*(i-1)}
	end
	local ground = engine.ground.build(2086116039)
	local s = T.new{surface="grass",ground=ground}
	T.prepare(s,{side=side,lineY=0,forwardY=line,advY=line,projectile="baton",
		pieces=pieces,targets=targets,batonId="b"})
	T.setTarget(s,x,y,false)
	T.setStance(s,x,line)
	if arc then T.setArc(s,arc) end
	local p = s.sol
	local L = T.playerLaunch(s,{back=p.back,releaseAngle=p.release,flickFrac=1,
		smoothness=1,shake=0,pull=1,how="stopped"})
	if count==1 then checkFlight(p,L,line) end
	local w = W.new{surface="grass",ground=ground,pieces=pieces,stakes=false,side=side}
	local b = W.launchBaton(w,x,line,L.swivel,L.loft,L.speed,L.tumble,L.tilt,"b",p.handZ,p.handFwd,L.tip)
	local k = w.byId.k1
	local first,grass,late
	w.onContact = function(t,a,other,_,net)
		if net <= 0 then return end
		if a==b and not other then grass = grass or t end
		if a==b and other==k then
			if not first then first = {time=t,impulse=0,energy=B.kinetic(k)} end
			if first.time==t then first.impulse = first.impulse + net end
			if grass then
				late = true
				expect.truthy(faceGap(b,k)<=W.tune.slop,"late push across a gap")
			end
		elseif other then
			expect.truthy(first and t>first.time,"second piece moved before the gap closed")
		end
	end
	while not W.isAtRest(w) do
		local before = W.energy(w)
		W.step(w)
		expect.truthy(W.energy(w)<=before+0.005,"energy gained in one step")
	end
	expect.eq(W.completion(w),"rest")
	expect.eq(w.firstContact.with,k.id)
	expect.truthy(first and grass and grass>first.time,"wood before grass")
	if count>1 and not arc then
		expect.truthy(late,"exercise the late push")
		-- At the old high release the tail hit turf only 29–37 ms
		-- after the face. Keep a clean follow-through on this pitch.
		expect.truthy(grass-first.time>0.040,"early ground contact")
	end
	-- Contact timestamps mark the start of the substep. The incoming
	-- rim can still be a few mm above its planned crossing there.
	expect.near(first.time,p.touchT,0.001,"time to the near face")
	expect.near(w.firstHit.z,p.aimZ,b.rc+0.003,"contact inside the end face")
	return first
end

for _,arc in ipairs{false,45,90,165} do
	test("packed row: first impulse and late support at ARC "..(arc or "default"),function()
		for _,side in ipairs{"A","B"} do
			local one,row = impact(side,arc,1),impact(side,arc,5)
			for _,key in ipairs{"time","energy","impulse"} do expect.near(row[key],one[key],1e-9,key) end
		end
	end)
end

test("the centered drive carries through before the tail touches grass",function()
	for _,side in ipairs{"A","B"} do
		for _,d in ipairs{1.5,1.6,1.7,1.9,2} do impact(side,false,5,d) end
	end
end)

-- An almost square first transfer from the packed 1.8 m throw. Both
-- sweeps see the far endpoint. The rounded return is a few microns
-- farther away than the face and should not supply a tilted normal.
test("a near-duplicate rim sample cannot tilt the far end of a face contact",function()
	local C = engine.collide.C
	local a,b = B.new("kubb"),B.new("kubb")
	B.setPose(a,1.3199999190499934,4.154330212223133,0.07692428818742135,
		0.9995836359076093,-0.028854026147831814,-1.505888086333503e-7,-8.727341189119028e-7)
	B.setPose(b,1.32,4.23,0.075,1,0,0,0)
	for _,sign in ipairs{-1,1} do
		engine.collide.reset()
		engine.collide.boxBox(a,b,0.005)
		expect.eq(C.n,2)
		expect.truthy(math.abs(C.px[1]-C.px[2])>0.057)
		for i=1,2 do
			expect.near(C.ny[i],sign,1e-8)
			expect.near(C.nz[i],0,1e-8)
			expect.near(C.sep[i],0.0014858,2e-7)
		end
		a,b = b,a
	end
end)

-- A fast edge striking a face above the ground. Reversing body order
-- and pitch must leave the impulse unchanged. Only the first collision
-- is in scope, so gravity, turf and later hits cannot hide errors.
local function edgeImpact(sign,reverse,refine)
	local w = W.new{stakes=false,fixtures=false,ground=false}
	w.law = {g=0,drag=0}
	local a,b = W.addBody(w,"kubb","a"),W.addBody(w,"kubb","b")
	if reverse then a,b = b,a end
	B.setPose(a,0,-sign*0.0763,1.0022,engine.quat.fromAxisAngle(1,0,0,-sign*0.0675))
	B.setPose(b,0,0,1,1,0,0,0)
	B.setVelocity(a,0,sign*2.785,1.202,-sign*36.97,0,0)
	W.wake(a)
	local before = W.energy(w)
	local at,load
	w.onContact = function(t,_,other,_,n)
		if other and n>0 then
			at = at or t
			load = (load or 0)+n
		end
	end
	-- Observe a single nominal 1/1920 s interval. In a whole tick
	-- the opposite ends can swing back together for a second impact.
	local dt,islands = W.tune.dt,W.tune.islands
	W.tune.dt,W.tune.islands = dt/(8*refine),1
	for _=1,refine do W.step(w) end
	W.tune.dt,W.tune.islands = dt,islands
	expect.truthy(at and at>0 and load>0)
	expect.truthy(W.energy(w)<before)
	for _,k in ipairs{a,b} do
		expect.near(k.vx,0,1e-10,"sideways speed")
		expect.near(k.wy,0,1e-9,"roll")
		expect.near(k.wz,0,1e-9,"yaw")
	end
	expect.near(a.vy+b.vy,sign*2.785,1e-10)
	expect.near(a.vz+b.vz,1.202,1e-10)
	return at,load
end

test("a symmetric edge impact shares friction and reaches the face before loading",function()
	local time,impulse = edgeImpact(1,false,32)
	for _,sign in ipairs{-1,1} do
		for _,reverse in ipairs{false,true} do
			local t,load = edgeImpact(sign,reverse,1)
			expect.near(t,time,0.000025,"approach timing")
			expect.near(load,impulse,0.001,"edge load")
		end
	end
end)

-- A glancing hit loads one end, then the other, then returns to
-- the first. Spacing contacts on one body alone changed the third
-- impulse when only the insertion order was reversed.
test("the third transfer of a glancing strike is independent of body order",function()
	local function glancing(reverse)
		local w = W.new{stakes=false,fixtures=false,ground=false}
		w.law = {g=0,drag=0}
		local a,b = W.addBody(w,"kubb","a"),W.addBody(w,"kubb","b")
		if reverse then a,b = b,a end
		B.setPose(a,-0.013558203839750689,-0.07363580565510279,0.99807964218165179,
			engine.quat.fromAxisAngle(1,0,0,0.027319830032734211))
		B.setPose(b,0,0,1,1,0,0,0)
		B.setVelocity(a,0.3310376750614677,3.716839660369704,1.7759100855901602,-13.797907731874012,0,0)
		W.wake(a)
		local before,at,loads = W.energy(w),nil,{}
		w.onContact = function(t,_,other,_,n)
			if not other or n<=0 then return end
			if t~=at then at=t; loads[#loads+1]=0 end
			loads[#loads] = loads[#loads]+n
		end
		W.step(w)
		expect.truthy(W.energy(w)<before)
		expect.eq(#loads,3)
		return b,loads
	end
	local a,left = glancing(false)
	local b,right = glancing(true)
	for i=1,3 do expect.near(left[i],right[i],1e-9) end
	for _,key in ipairs{"vx","vy","vz","wx","wy","wz"} do expect.near(a[key],b[key],1e-9,key) end
end)
