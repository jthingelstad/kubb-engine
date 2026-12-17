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
