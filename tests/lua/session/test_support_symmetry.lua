import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local W,B = tw.world,tw.body

-- A 1.8 m advantage-line throw. Mirror the launch about the target's
-- centre plane and compare at the first wood impulse, before other hits.
local function impact(yaw)
	local w=W.new{surface="grass",ground=tw.ground.build(0),stakes=false}
	local k=W.addPiece(w,{id="k",kind="kubb",x=0,y=4.15})
	local b=W.launchBaton(w,0,2.35,yaw,-4.37616,7.03851,5.55132,0,"b",0.519013,0.025,0.303648)
	local result
	w.onContact=function(_,a,c)
		if c and not result then
			result={b.vx,k.vx,b.wy,k.wy,b.wz,k.wz,b.vy,k.vy,b.vz,k.vz,b.wx,k.wx}
		end
	end
	for _=1,80 do
		W.step(w)
		if result then break end
	end
	expect.eq(w.firstContact.with,"k")
	expect.truthy(result[8]>0)
	return result
end

local function patch(title,fn)
	test(title,function()
		local t=W.tune
		local keys={"contactOnPressure","groundDisk","warmClosing","releaseDig","groundSub",
			"supportPatch","contactFrame"}
		local saved={dt=t.dt,islands=t.islands,overlapIterations=t.overlapIterations}
		t.overlapIterations=32
		for _,key in ipairs(keys) do saved[key],t[key]=t[key],1 end
		local rounded=B.tune.rounded
		B.tune.rounded=1
		local ok,err=pcall(fn,t)
		B.tune.rounded=rounded
		for key,v in pairs(saved) do t[key]=v end
		if not ok then error(err,0) end
	end)
end

patch("mirroring the launch mirrors both bodies at first impact",function()
	for _,yaw in ipairs{0,0.00555,0.01666} do
		local left,right=impact(yaw),impact(-yaw)
		for i,v in ipairs(left) do
			-- Angular velocity is axial, hence wy and wz change signs.
			expect.near(v,i<=6 and -right[i] or right[i],1e-7)
		end
	end
end)

patch("each loaded corner stays inside its own friction disk",function(t)
	t.dt,t.islands=1/1920,0
	for _,x in ipairs{-0.03,-0.02,0,0.02,0.03} do
		local w=W.new{surface="grass",ground=tw.ground.build(0),stakes=false}
		local k=W.addPiece(w,{id="k",kind="kubb",x=0,y=0})
		W.launchBaton(w,x,-0.1852,0,0,7,0,0,"b",0.125,0,math.pi/2)
		local initial=W.energy(w)
		W.step(w)
		expect.eq(w.firstContact.with,"k")
		expect.truthy(k.groundImpulse>0)
		expect.truthy(W.energy(w)<initial)
		for i=1,8 do
			local mu=w.surface.mu*(1+k.gDig[i])*k.gMf[i]+k.gBite[i]
			local force=math.sqrt(k.gT1[i]^2+k.gT2[i]^2)
			expect.truthy(force<=mu*k.gN[i]+1e-10)
		end
	end
end)

patch("a speculative corner unloaded during rebound cannot report a hit",function(t)
	t.dt,t.islands=1/1920,0
	local w=W.new{stakes=false,ground=tw.ground.build(0)}
	local b=W.launchKubb(w,"k",0,0,0,0,0,0)
	-- Every corner begins clear. A fast roll loads one side. A
	-- different corner briefly picks up pressure during restitution.
	B.setPose(b,0,0,b.hz+0.00001,1,0,0,0)
	b.vx,b.vy,b.vz,b.wx,b.wy,b.wz=1,0,-0.5,50,10,0
	local events=0
	w.onContact=function(_,a,c,peak,net)
		expect.truthy(peak>0 and net>0)
		events=events+1
	end
	W.step(w)
	expect.truthy(events>0)
	expect.eq(w.firstContact.with,"ground")
end)

patch("separate ground patches keep their own contact geometry between passes",function(t)
	t.dt,t.islands=1/1920,0
	-- The flat baton end and the spinning block have different contact
	-- arms and inertias. Swap the order of the pooled solver records.
	local function drop(first,second)
		local w=W.new{stakes=false,ground=tw.ground.build(0)}
		for _,kind in ipairs{first,second} do
			local x=kind=="kubb" and -1 or 1
			local b=W.addPiece(w,{id=kind,kind=kind,x=x,y=0,qw=1,qx=0,qy=0,qz=0})
			b.awake=true
			b.vx,b.vy,b.vz,b.wx,b.wy,b.wz=x,-0.2,-1,0.5,x,12
		end
		W.step(w)
		for _,kind in ipairs{first,second} do expect.truthy(w.byId[kind].groundImpulse>0) end
		return w
	end
	local a,b=drop("baton","kubb"),drop("kubb","baton")
	for _,kind in ipairs{"baton","kubb"} do
		for _,k in ipairs{"vx","vy","vz","wx","wy","wz","groundImpulse"} do
			expect.eq(a.byId[kind][k],b.byId[kind][k],kind.." "..k)
		end
	end
end)

patch("wood woken without pressure starts from its own velocity",function(t)
	-- Isolate two sleeping pieces just as their support leaves. The
	-- separating face wakes them, but supplies no impulse to either.
	t.islands=0
	for _,side in ipairs{"A","B"} do
		for _,order in ipairs{"ab","ba"} do
			local w=W.new{surface="grass",ground=tw.ground.build(0),stakes=false,side=side}
			for id in order:gmatch(".") do
				local b=W.addPiece(w,{kind="kubb",id=id,x=0,y=0})
				B.setPose(b,id=="a" and 1 or 1.07,0,0.25,1,0,0,0)
			end
			W.launch(w,"kubb","p",0.93000001,0,0.25,1,0,0,0,-1,0,0,0,0,0)
			W.step(w)
			for _,id in ipairs{"a","b"} do
				local b=w.byId[id]
				expect.truthy(b.awake)
				expect.eq(b.x,id=="a" and 1 or 1.07)
				expect.near(b.z,0.25-0.5*t.g*t.dt^2,1e-12)
			end
		end
	end
end)

patch("a load from a moving neighbor interrupts sleep even with a zero timer",function(t)
	-- Reduced from the sand drill at 1:154. The first Kubb is one step
	-- from sleep as the other slides against it, still above sleep speed.
	for _,surface in ipairs{"sand","grass"} do
		local w=W.new{surface=surface,stakes=false,groundSeed=1456587941}
		local a=W.addPiece(w,{id="a",kind="kubb",x=0,y=4})
		local b=W.addPiece(w,{id="b",kind="kubb",x=0.07,y=4})
		W.wake(a)
		W.wake(b)
		a.sleepTime=t.sleepTime-t.dt
		b.vx,b.vy=-0.01,0.1
		W.step(w)
		expect.eq(a.mateMin,0)
		expect.truthy(b.vy>t.sleepLin)
		expect.truthy(a.awake)
		W.step(w)
		expect.truthy(a.awake)
		W.run(w)
		expect.eq(W.completion(w),"rest")
	end
end)

patch("overlap correction does not change a separate sliding piece",function(t)
	local function slide(n)
		local w=W.new{surface="grass",stakes=false,ground=tw.ground.build(0)}
		local k=W.addPiece(w,{id="k",kind="kubb",x=0,y=4})
		W.wake(k)
		k.vx,k.vy,k.wx=0.02,-0.10,0.5
		for i=1,n do
			local x=i==1 and 1 or -1
			for j=0,1 do
				W.wake(W.addPiece(w,{id="p"..i..j,x=x+j*0.069,y=4,kind="kubb"}))
			end
		end
		W.step(w)
		return {k.x,k.y,k.z,k.vx,k.vy,k.vz,k.wx,k.wy,k.wz}
	end
	local single=slide(0)
	for n=1,2 do
		for i,value in ipairs(slide(n)) do expect.eq(value,single[i]) end
	end
end)
