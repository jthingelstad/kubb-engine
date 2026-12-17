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
test("turning a drill and steady wind together preserves the ground impulse",function()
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
test("the sliding corner of a drill cannot add energy on sand", function()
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
		-- The third step of this slide used to integrate a loaded
		-- contact and then drop it entirely in the relaxation pass.
		for _=1,2 do
			local before=W.energy(w)
			W.step(w)
			expect.truthy(W.energy(w)<before,"ground added energy during a slide")
			expect.truthy(b.groundImpulse>0,"ground pressure cycled back to zero")
		end
		W.run(w)
		expect.eq(W.completion(w),"rest")
	end)
	t.contactOnPressure,t.groundDisk,t.warmClosing,B.tune.rounded,t.releaseDig=table.unpack(saved)
	if not ok then error(err,0) end
end)
