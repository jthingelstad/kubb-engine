-- A stack needs a load path to the pitch. The last contact of a block
-- is often the one above it, which is no evidence either way.
import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local W,B = tw.world,tw.body
local t = W.tune

local function trial(name,run)
	test("support graph: "..name,function()
		local saved,rounded = {},B.tune.rounded
		for k,v in pairs{supportGraph=1,contactOnPressure=1,supportPatch=1,contactFrame=1,
				groundDisk=1,groundSub=1,warmClosing=1,pairDisk=1,contactIterations=32} do
			saved[k],t[k] = t[k],v
		end
		B.tune.rounded = 1
		local ok,err = pcall(run)
		for k,v in pairs(saved) do t[k] = v end
		B.tune.rounded = rounded
		if not ok then error(err,0) end
	end)
end

local function stack(order,height)
	local w,bodies = W.new{surface="grass",stakes=false},{}
	for _,i in ipairs(order) do
		local b = W.addBody(w,"kubb","k"..i)
		bodies[i] = b
		B.setPose(b,0,4,(2*i-1)*b.hz+height)
		W.wake(b)
	end
	return w,bodies
end

trial("load travels through all tiers regardless of pair order",function()
	for _,order in ipairs{{1,2,3,4},{4,3,2,1},{3,1,4,2}} do
		local w,bodies = stack(order,0)
		W.step(w)
		expect.truthy(bodies[1].groundImpulse>0)
		for i,b in ipairs(bodies) do
			if i>1 then expect.eq(b.groundImpulse,0) end
			expect.near(b.sleepTime,t.dt,1e-10)
			expect.truthy(b.awake)
		end
		W.run(w,t.sleepTime+t.dt)
		expect.eq(W.completion(w),"rest")
		expect.truthy(w.time>=t.sleepTime-1e-10)
	end
end)

trial("loaded neighbours in flight do not support one another",function()
	local w,bodies = stack({1,2,3},.3)
	-- Near the apex: all slow enough to sleep, still pressing together.
	for i,b in ipairs(bodies) do b.vz = t.g*t.dt+(2-i)*.001 end
	local loaded = {}
	w.onContact = function(_,a,b,_,net)
		if b and net>0 then loaded[a],loaded[b] = true,true end
	end
	W.step(w)
	for _,b in ipairs(bodies) do
		expect.truthy(loaded[b])
		expect.eq(b.groundImpulse,0)
		expect.truthy(math.abs(b.vz)<t.sleepLin)
		expect.eq(b.sleepTime,0)
		expect.truthy(b.awake)
	end
end)

trial("a loaded stack that is sliding still needs time to settle",function()
	local w,bodies = stack({1,2,3},0)
	for _,b in ipairs(bodies) do b.vx = 1 end
	W.step(w)
	expect.truthy(bodies[1].groundImpulse>0)
	for _,b in ipairs(bodies) do
		expect.truthy(b.vx>t.sleepLin)
		expect.eq(b.sleepTime,0)
		expect.truthy(b.awake)
	end
end)
