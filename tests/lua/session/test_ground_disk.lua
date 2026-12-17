-- A uniform, flat pitch has no preferred heading. Rotate wind with the
-- release and measure the response in the original throwing frame.
import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local W,B,C=tw.world,tw.body,tw.collide.C
local uniform=tw.ground.build(0)
local function impact(side,spin,deg,wind)
	local yaw=math.rad(deg)
	local c,s=math.cos(yaw),math.sin(yaw)
	local w=W.new{surface="grass",ground=uniform,stakes=false,side=side,windX=c*wind,windY=-s*wind}
	local b=W.launchDrill(w,"k",0.4,4,yaw,-28,7,43,18,spin,1,0)
	b.z=b.z-B.lowestZ(b)+0.033
	local before
	for _=1,6 do
		before=W.energy(w)
		W.step(w)
		if w.firstContact then break end
	end
	expect.eq(w.firstContact.with,"ground")
	expect.truthy(W.energy(w)<before)
	local slots=0
	for i=1,C.n do
		local k=C.slot[i]
		if b.gN[k]>0 then slots=slots+2^k end
	end
	local result={slots=slots,step=w.steps,impulse=b.groundImpulse,
		side=b.vx*c-b.vy*s,forward=b.vx*s+b.vy*c,vertical=b.vz,
		spin=b.r13*b.wx+b.r23*b.wy+b.r33*b.wz}
	W.run(w)
	expect.eq(W.completion(w),"rest")
	return result
end
-- These invariants apply to single contacts and to the joint solve,
-- including a corner in the search margin that carries no pressure.
local function both(name,fn)
	for _,patch in ipairs{0,1} do
		test(name..(patch==1 and " (joint support)" or ""),function()
			local t=W.tune
			local old,frame=t.supportPatch,t.contactFrame
			t.supportPatch,t.contactFrame=patch,patch
			local ok,err=pcall(fn)
			t.supportPatch,t.contactFrame=old,frame
			if not ok then error(err,0) end
		end)
	end
end

both("turning a drill and steady wind together preserves the ground impulse",function()
	local pressure,disk,warm,rounded=W.tune.contactOnPressure,W.tune.groundDisk,W.tune.warmClosing,B.tune.rounded
	W.tune.contactOnPressure,W.tune.groundDisk,W.tune.warmClosing,B.tune.rounded=1,1,1,1
	local ok,err=pcall(function()
		for _,side in ipairs{"A","B"} do
			for _,spin in ipairs{-69,-47,-25,25,47,69} do
				for _,wind in ipairs{0,2} do
					local ref=impact(side,spin,0,wind)
					for _,deg in ipairs{15,30,45,60,75,90} do
						local sample=impact(side,spin,deg,wind)
						for key,v in pairs(ref) do
							expect.near(sample[key],v,1e-8,key.." at "..deg.." degrees")
						end
					end
				end
			end
		end
	end)
	W.tune.contactOnPressure,W.tune.groundDisk,W.tune.warmClosing,B.tune.rounded=pressure,disk,warm,rounded
	if not ok then error(err,0) end
end)

-- Sand, physfuzz 9237:39 reduced to just its drilled kubb.
both("the sliding corner of a drill cannot add energy on sand", function()
	local t=W.tune
	local saved={t.contactOnPressure,t.groundDisk,t.warmClosing,B.tune.rounded,t.releaseDig}
	t.contactOnPressure,t.groundDisk,t.warmClosing,B.tune.rounded,t.releaseDig=1,1,1,1,1
	local ok,err=pcall(function()
		local w=W.new{surface="sand",stakes=false}
		local b=W.launchDrill(w,"t1",-1.9,0,0.023719959368976407,52.078391786078193,
			6.430963916972412,37.921608213921807,0,3,0,1)
		for _=1,350 do
			W.step(w)
			if w.firstContact then break end
		end
		expect.eq(w.firstContact.with,"ground")
		-- The corner can leave the sand between loads, even within one
		-- tick. Count net pressure over every substep, not only the last.
		local net,loaded=0,0
		w.onContact=function(_,piece,other,_,impulse)
			if piece==b and not other then net=net+impulse end
		end
		for _=1,60 do
			net=0
			local before=W.energy(w)
			W.step(w)
			if net>0 then
				expect.truthy(W.energy(w)<before,"ground added energy during a slide")
				loaded=loaded+1
				if loaded==2 then break end
			else
				expect.near(W.energy(w),before,1e-10,"energy changed without a ground impulse")
			end
		end
		expect.eq(loaded,2,"two loaded ticks after landing")
		w.onContact=nil
		W.run(w)
		expect.eq(W.completion(w),"rest")
	end)
	t.contactOnPressure,t.groundDisk,t.warmClosing,B.tune.rounded,t.releaseDig=table.unpack(saved)
	if not ok then error(err,0) end
end)

local function substeps(name, fn)
	both(name, function()
		local t=W.tune
		local saved={t.contactOnPressure,t.groundDisk,t.warmClosing,t.releaseDig,t.groundSub,B.tune.rounded}
		t.contactOnPressure,t.groundDisk,t.warmClosing,t.releaseDig,t.groundSub,B.tune.rounded=1,1,1,1,1,1
		local ok,err=pcall(fn,t)
		t.contactOnPressure,t.groundDisk,t.warmClosing,t.releaseDig,t.groundSub,B.tune.rounded=table.unpack(saved)
		if not ok then error(err,0) end
	end)
end

substeps("a King's sand landing is not repeated when the step grows", function()
	-- Flat on its long side. This short descent ends in the last
	-- substep, then the slower King returns to an ordinary step.
	local w=W.new{surface="sand",stakes=false}
	local c=math.sqrt(0.5)
	local k=W.launch(w,"king","king",0,4,0,c,0,c,0,0,0,-1.5,0,0,0)
	k.z=k.z-B.lowestZ(k)+0.006
	W.step(w)
	expect.eq(k.impact,k.runNow)
	local energy=W.energy(w)
	W.step(w)
	expect.truthy(k.dtNow>k.dtPrev)
	expect.truthy(W.energy(w)<=energy,"the cached landing was scaled as sustained pressure")
	W.run(w)
	expect.eq(W.completion(w),"rest")
end)

test("an untouched gap cannot wake a sleeping neighbour again",function()
	local t=W.tune
	local saved={t.contactOnPressure,t.groundSub,B.tune.rounded}
	t.contactOnPressure,t.groundSub,B.tune.rounded=1,1,1
	local function wakes(reverse,v,gap)
		local a={kind="kubb",id="sliding",x=0,y=4}
		local b={kind="kubb",id="settled",x=2*B.kinds.kubb.hx+gap,y=4}
		local w=W.new{surface="snow",stakes=false,pieces=reverse and {b,a} or {a,b}}
		local moving,asleep=w.byId.sliding,w.byId.settled
		asleep.everAwake=true
		W.wake(moving)
		moving.vx=v
		W.step(w)
		return asleep.awake
	end
	local ok,err=pcall(function()
		for _,reverse in ipairs{false,true} do
			expect.eq(wakes(reverse,0.1,0.001),false)
			expect.eq(wakes(reverse,-0.1,0.0001),false)
			expect.eq(wakes(reverse,0.1,0.0001),true)
		end
	end)
	t.contactOnPressure,t.groundSub,B.tune.rounded=table.unpack(saved)
	if not ok then error(err,0) end
end)

substeps("a Kubb falling onto a grounded baton cannot drive a second bounce from the grass", function(t)
	for _,speed in ipairs{0.8,1.6} do
		local w=W.new{surface="grass",stakes=false,pieces={{id="b",kind="baton",x=0,y=4}}}
		local b=w.byId.b
		-- Approach one end of the baton during the final substep.
		local h=2*b.r+B.kinds.kubb.hz+speed*t.dt*15/16
		W.launch(w,"kubb","k",0,4.13,h,1,0,0,0,0,0,-speed,0,0,0)
		W.step(w)
		expect.eq(w.firstHit.with,"b")
		expect.truthy(b.groundImpulse>0)
		local e=W.energy(w)
		W.step(w)
		expect.truthy(W.energy(w)<=e,"a previous ground reaction was replayed")
	end
end)

substeps("a touching row stays asleep until the first baton impact", function()
	local blocks={}
	for i=1,5 do
		blocks[i]={kind="kubb",id="k"..i,x=0,y=4+(i-1)*2*B.kinds.kubb.hy}
	end
	local w=W.new{surface="grass",stakes=false,pieces=blocks}
	-- Within the search margin, but still short of the first face
	-- after one step. The second step closes the remaining gap.
	local gap=0.0014
	local y=4-B.kinds.kubb.hy-B.kinds.baton.length/2-gap
	W.launchBaton(w,0,y,0,0,0.2,0,0,"b",0.08,0,math.pi/2)
	W.step(w)
	expect.truthy(not w.firstContact)
	for i=1,5 do expect.eq(w.byId["k"..i].awake,false,"early wake k"..i) end
	W.step(w)
	expect.eq(w.firstHit.with,"k1")
	for i=1,5 do expect.eq(w.byId["k"..i].awake,true,"missed wake k"..i) end
end)

substeps("a slower collision cannot multiply its pressure on the next full step", function()
	-- A falling block meets the side of a fallen one at less
	-- than the bounce speed, but still transfers an impulse.
	local c=math.sqrt(0.5)
	local w=W.new{surface="grass",stakes=false,pieces={
		{id="base",kind="kubb",x=0,y=4,qw=c,qx=-c,qy=0,qz=0}
	}}
	local base=w.byId.base
	local h=2*base.hx+B.kinds.kubb.hz+0.0008
	W.launch(w,"kubb","k",0,4+base.hz,h,1,0,0,0,0,-0.36,-0.35,0,0,0)
	W.step(w)
	expect.eq(w.firstHit.with,"base")
	expect.truthy(base.groundImpulse>0)
	expect.truthy(base.bounceStep~=base.runNow and base.impact~=base.runNow)
	local e=W.energy(w)
	W.step(w)
	expect.truthy(base.dtNow>base.dtPrev)
	expect.truthy(W.energy(w)<=e,"the longer step multiplied an earlier load")
end)
