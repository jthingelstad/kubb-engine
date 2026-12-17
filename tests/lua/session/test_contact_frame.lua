import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local W,B = tw.world,tw.body

-- Compare impulses in the frame in which the solver formed its contact
-- arms. The integrator has already advanced the rendered poses by the
-- time we observe them. The origin is 1 m above the pitch.
local function aboutY(b)
	local frame={}
	for k,v in pairs(b) do frame[k]=v end
	return function()
		frame.wx,frame.wy,frame.wz=b.wx,b.wy,b.wz
		local _,spin=B.angularMomentum(frame)
		return spin+b.m*((frame.z-1)*b.vx-frame.x*b.vz)
	end
end

-- Strike a spinning Kubb in midair. There is no external torque, and
-- the separation between the two surfaces is along the face normal
-- (+/- y), so even a speculative gap cannot change momentum about y.
local function airborne(x,spin)
	local w=W.new{surface="grass",stakes=false}
	w.law={g=0,drag=0}
	local k=W.addPiece(w,{id="k",kind="kubb",x=0,y=0})
	k.z=k.z+1
	W.wake(k)
	k.wz=spin
	local b=W.launchBaton(w,x,-0.1852,0,0,7,0,0,"b",1.1,0,math.pi/2)
	local block,baton=aboutY(k),aboutY(b)
	local before=block()+baton()
	local after
	w.onContact=function(_,a,c)
		if c and not after then after=block()+baton() end
	end
	W.step(w)
	expect.eq(w.firstContact.with,"k")
	expect.truthy(k.vy>0)
	expect.near(after,before,1e-12)
end

test("a rim impact uses the original inertia through relaxation and rebound",function()
	local t=W.tune
	-- Inspect the solver's frozen frame before momentum transport
	-- to the rotated frame (covered by test_contact_momentum).
	local transport=t.contactMomentum
	t.contactMomentum=0
	local frame,rounded=t.contactFrame,B.tune.rounded
	t.contactFrame,B.tune.rounded=1,1
	local ok,err=pcall(function()
		for _,x in ipairs{-0.03,-0.02,0.02,0.03} do
			for _,spin in ipairs{-30,30} do airborne(x,spin) end
		end
	end)
	t.contactFrame,B.tune.rounded,t.contactMomentum=frame,rounded,transport
	if not ok then error(err,0) end
end)
