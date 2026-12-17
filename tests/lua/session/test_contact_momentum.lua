-- A gyro prediction is a change of angular velocity, not an impulse. Check
-- the world angular momentum on both sides of a loaded step and in flight.
import "session/api"
tw.web.session.useTune("pointer")
local W, B = tw.world, tw.body
local t = W.tune

local function trial(name, run)
	test("contact momentum: " .. name, function()
		local saved, lone = {}, W.loneFlight
		local function set(values, changes)
			local old = {}
			for k,v in pairs(changes) do old[k],values[k] = values[k],v end
			saved[values] = old
		end
		set(W.surfaces.grass,{impactStiffness=0}) -- frozen rigid-plane impulse budgets
		set(B.tune,{realWeights=0, rounded=1, profileInertia=1})
		set(tw.flight.tune.dragK,{kubb=tw.tune.faithfulplan.dragFor("kubb")})
		set(t,{dt=1/240, islands=8, contactIterations=32, contactMomentum=1,
			contactFrame=1, contactOnPressure=1, airSplit=1, freeTurn=1, groundDisk=1,
			groundSub=1, groundSplit=1, releaseDig=1, coupledDig=1, supportPatch=1,
			warmClosing=1, supportDrag=1, supportGraph=1})
		local ok,err = pcall(run)
		for values,old in pairs(saved) do
			for k,v in pairs(old) do values[k] = v end
		end
		W.loneFlight = lone
		if not ok then error(err,0) end
	end)
end

trial("a sliding corner changes angular momentum by r cross J", function()
	-- One substep of a subsequent bounce. A uniform surface without a
	-- resisting couple lets us get J independently from linear momentum.
	local surface = {}
	for k,v in pairs(W.surfaces.grass) do surface[k] = v end
	surface.texture, surface.dig, surface.bite = nil, 0, 0
	t.islands, t.dt = 0, 1/1920
	for _, spin in ipairs{-69,25,69} do
		local w = W.new{surface=surface,ground=false,stakes=false}
		local b = W.launch(w,"kubb","k",W.drillLaunchState(0,4,0.2,32,7,58,23,spin,5))
		w.firstContact = {with="ground"}
		b.z, b.vz = b.z-B.lowestZ(b)+0.0002, -4
		local x,y,z = b.x,b.y,b.z
		local vx,vy,vz = b.vx,b.vy,b.vz
		local lx,ly,lz = B.angularMomentum(b)
		local rz = B.lowestZ(b)-z
		local hits = 0
		w.onGround = function(_,a,_,px,py)
			hits = hits+1
			local rx,ry = px-x,py-y
			local jx,jy,jz = a.m*(a.vx-vx), a.m*(a.vy-vy), a.m*(a.vz-vz+t.g*t.dt)
			expect.truthy(jz>0 and jx*jx+jy*jy>1e-6)
			local u,v,q = B.angularMomentum(a)
			expect.near(u-lx,ry*jz-rz*jy,1e-11)
			expect.near(v-ly,rz*jx-rx*jz,1e-11)
			expect.near(q-lz,rx*jy-ry*jx,1e-11)
		end
		W.step(w)
		expect.eq(hits,1)
	end
end)

trial("between bounces the free gyro keeps momentum and energy", function()
	for _, fast in ipairs{true,false} do
		W.loneFlight = fast
		local w = W.new{surface="grass",ground=false,stakes=false}
		local b = W.launch(w,"kubb","k",0,4,1,1,0,0,0,0,0,0,23,-11,-69)
		w.firstContact = {with="ground"}
		local x,y,z = B.angularMomentum(b)
		local energy = B.energy(b,t.g)
		for _=1,72 do
			W.step(w)
			expect.eq(w.contacts,0)
			local u,v,q = B.angularMomentum(b)
			expect.near(u,x,1e-11)
			expect.near(v,y,1e-11)
			expect.near(q,z,1e-11)
			expect.near(B.energy(b,t.g),energy,1e-10)
		end
	end
end)

-- Frozen physical launches from a 240 Hz low-arc drill on each pitch side.
-- The independently summed first-contact budget is the incident momentum
-- plus the ground impulse about the centre and the turf's resisting couple
-- (kg m²/s). It was measured in the original contact frame before rotation.
local shots = {
	{seed=7316, side="A", x=0.8300000000000001, speed=6.3348782600150955, heading=0.012209817458054245,
		before={-0.002044941126,-0.011865658774,0.018744487363},
		ground={-0.039894848705,0.019620808977,-0.001400063655},
		dig={0.004052327711,-0.001416198120,-0.000693880806}},
	{seed=7331, side="B", x=-1.33, speed=5.35802941865676, heading=0.01099125094917095,
		before={-0.001387515965,-0.011833496459,0.018824790167},
		ground={-0.037938030078,0.012931444885,-0.006116589624},
		dig={0.002924913043,-0.000511343145,-0.000274438224}},
}

trial("a spinning drill carries the first ground impulse through its turn", function()
	for _, s in ipairs(shots) do
		local w = W.new{scene="day",surface="grass",side=s.side,
			ground=tw.web.session.groundFor(s.seed,"day","grass")}
		local b = W.launchDrill(w,"k",s.x,0,s.heading,32,s.speed,58,0,-69,0,0)
		local first
		w.onContact = function(_,a,other,_,j)
			if first or other or j<=0 then return end
			first = {B.angularMomentum(a)}
		end
		W.run(w)
		expect.eq(W.completion(w),"rest")
		expect.truthy(first)
		for i=1,3 do
			expect.near(first[i],s.before[i]+s.ground[i]+s.dig[i],1e-9,"seed "..s.seed)
		end
		expect.truthy(math.abs(b.r33)<0.001,"seed "..s.seed.." settled on a side")
	end
end)
