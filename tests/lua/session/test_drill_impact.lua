-- Looking ahead for a rolling corner must not change the piece in flight.
import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local W,B = tw.world,tw.body

-- The three reduced examples below observe the impulse at the
-- end of one unsplit step. A later substep can already be in flight.
local function single(name, run)
	test(name,function()
		local t,w = W.tune,W.surfaces.grass
		local sub, stiffness = t.groundSub,w.impactStiffness
		t.groundSub,w.impactStiffness = 0,nil
		local ok,err=pcall(run)
		t.groundSub,w.impactStiffness = sub,stiffness
		if not ok then error(err,0) end
	end)
end

local function probe(side,spin,height)
	local w=W.new{surface="grass",stakes=false,side=side}
	local b=W.launchDrill(w,"k",0.4,4,0,-28,7,43,18,spin,1,0)
	b.z=b.z-B.lowestZ(b)+height
	W.step(w)
	W.step(w)
	return w,b
end

single("a drill feels the ground only once it presses, in both pitch frames", function()
	local pressure,rounded=W.tune.contactOnPressure,B.tune.rounded
	W.tune.contactOnPressure,B.tune.rounded=1,1
	local ok,err=pcall(function()
		for _,side in ipairs{"A","B"} do
			for _,spin in ipairs{-25,25} do
				-- At 33 mm initial clearance the second step finds a candidate
				-- corner, still several mm off the turf. Raise an identical
				-- drill by 300 mm to give the free-flight reference.
				local w,b=probe(side,spin,0.033)
				local high,ref=probe(side,spin,0.333)
				expect.truthy(w.contacts>0 and high.contacts==0)
				expect.truthy(B.lowestZ(b)>0 and not w.firstContact)
				expect.eq(b.groundImpulse,0)
				expect.eq(b.dig,0)
				expect.near(ref.z-b.z,0.3,1e-10)
				for _,k in ipairs{"x","y","vx","vy","vz","wx","wy","wz","qw","qx","qy","qz"} do
					expect.near(b[k],ref[k],1e-10,k)
				end
				-- On the next step the same corner meets real resistance.
				local energy=B.kinetic(b)
				W.step(w)
				expect.eq(w.firstContact.with,"ground")
				expect.truthy(b.groundImpulse>0 and b.dig>0)
				expect.truthy(B.kinetic(b)<energy)
				W.run(w)
				expect.eq(W.completion(w),"rest")
			end
		end
	end)
	W.tune.contactOnPressure,B.tune.rounded=pressure,rounded
	if not ok then error(err,0) end
end)

single("a bounce leaves the previous turf resistance behind", function()
	local t = W.tune
	local saved = {t.contactOnPressure,t.groundDisk,t.warmClosing,B.tune.rounded,W.loneFlight,t.releaseDig}
	t.contactOnPressure,t.groundDisk,t.warmClosing,B.tune.rounded,t.releaseDig = 1,1,1,1,1
	local ok,err=pcall(function()
		for _,fast in ipairs{false,true} do
			W.loneFlight=fast
			local w=W.new{surface="grass",ground=tw.ground.build(0),stakes=false,side="A"}
			local b=W.launchDrill(w,"k",0.4,4,0,-28,7,56,18,47,1,0)
			b.z=b.z-B.lowestZ(b)+0.033
			local caught,air
			for _=1,80 do
				W.step(w)
				if b.groundImpulse>0 and b.dig>0 then caught=true end
				if caught and b.groundImpulse<=0 and B.lowestZ(b)>0.030 then
					air=true
					expect.eq(b.dig,0)
				end
			end
			expect.truthy(caught and air)
			W.run(w)
			expect.eq(W.completion(w),"rest")
			-- Also exercise a saved lever on a step high enough to
			-- bypass the general solver in the fast path.
			w=W.new{surface="grass",stakes=false}
			b=W.launchDrill(w,"k",0.4,4,0,-28,7,56,18,47,1,0)
			b.z,b.dig=1,0.002
			W.step(w)
			expect.eq(w.loneStep==w.steps,fast)
			expect.eq(b.dig,0)
		end
	end)
	t.contactOnPressure,t.groundDisk,t.warmClosing,B.tune.rounded,W.loneFlight,t.releaseDig=table.unpack(saved)
	if not ok then error(err,0) end
end)

-- The two lower corners are in the swept margin. Only one can reach
-- the pitch after its pressure arrests the descent. Check the actual
-- support at the end of the impact step, without specifying a final lie.
single("a trial impulse cannot make a separated corner bounce",function()
	local t=W.tune
	local saved={t.contactOnPressure,t.groundDisk,t.warmClosing,t.releaseDig,B.tune.rounded}
	t.contactOnPressure,t.groundDisk,t.warmClosing,t.releaseDig,B.tune.rounded=1,1,1,1,1
	local ok,err=pcall(function()
		for _,toss in ipairs{
			{276,1.3778012956751522,-0.013055782469655114,6.613385114610039,25},
			{368,1.5074120690183825,0.021210488000321943,6.127203749408342,-25}
		} do
			local seed,x,yaw,speed,spin=table.unpack(toss)
			local w=W.new{surface="grass",ground=tw.web.session.groundFor(seed,"day","grass"),
				side="B",stakes=false}
			local b=W.launchDrill(w,"k",x,0,yaw,47,speed,43,0,spin,0,0)
			local events=0
			w.onGround=function() events=events+1 end
			for _=1,350 do
				expect.near(b.r13*b.wx+b.r23*b.wy+b.r33*b.wz,spin,1e-8)
				W.step(w)
				if w.firstContact then break end
			end
			expect.eq(w.firstContact.with,"ground")
			expect.truthy(b.groundImpulse>0)
			tw.collide.reset()
			tw.collide.groundBox(b,t.margin)
			expect.eq(tw.collide.C.n,1)
			local k=tw.collide.C.slot[1]
			expect.near(b.gN[k],b.groundImpulse,1e-9,"seed "..seed.." only the touching corner can press")
			expect.eq(events,1)
			W.run(w)
			expect.eq(W.completion(w),"rest")
		end
	end)
	t.contactOnPressure,t.groundDisk,t.warmClosing,t.releaseDig,B.tune.rounded=table.unpack(saved)
	if not ok then error(err,0) end
end)

-- A sleeping Kubb 18 cm behind the drill is close enough to trigger
-- narrow steps, but the moving Kubb is travelling away and never hits it.
test("nearby untouched wood cannot change the first landing",function()
	local t=W.tune
	local saved={t.contactOnPressure,t.groundDisk,t.warmClosing,t.releaseDig,t.groundSub,B.tune.rounded,W.loneFlight}
	t.contactOnPressure,t.groundDisk,t.warmClosing,t.releaseDig,t.groundSub,B.tune.rounded=1,1,1,1,1,1
	local function impact(side,spin,h,near)
		local w=W.new{surface="grass",stakes=false,ground=tw.ground.build(0),side=side}
		if near then W.addPiece(w,{kind="kubb",id="behind",x=0.4,y=3.82}) end
		local b=W.launchDrill(w,"k",0.4,4,0,-28,7,43,18,spin,1,0)
		b.z=b.z-B.lowestZ(b)+h
		for _=1,10 do
			W.step(w)
			if w.firstContact then break end
		end
		expect.eq(w.firstContact.with,"ground")
		expect.truthy(not w.firstHit)
		if near then expect.truthy(not w.byId.behind.everAwake) end
		return {w.firstContact.t,b.vx,b.vy,b.vz,b.wx,b.wy,b.wz,B.kinetic(b)}
	end
	local ok,err=pcall(function()
		for _,side in ipairs{"A","B"} do
			for _,spin in ipairs{-69,-47,-25,25,47,69} do
				for _,h in ipairs{0.006,0.012,0.021} do
					W.loneFlight=false
					local nearby=impact(side,spin,h,true)
					for _,fast in ipairs{false,true} do
						W.loneFlight=fast
						local empty=impact(side,spin,h,false)
						for i,v in ipairs(nearby) do expect.near(empty[i],v,1e-8) end
					end
				end
			end
		end
	end)
	t.contactOnPressure,t.groundDisk,t.warmClosing,t.releaseDig,t.groundSub,B.tune.rounded,W.loneFlight=table.unpack(saved)
	if not ok then error(err,0) end
end)
