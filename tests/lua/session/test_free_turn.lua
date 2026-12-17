import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local W, B = tw.world, tw.body

-- From a bounce in Pro seed 901. Start in the air in the local frame
-- of the wood. Nothing can supply an angular impulse on the way down.
local function flight(kind, side, cross, spin)
	local w = W.new{surface="grass", ground=tw.ground.build(0), stakes=false, side=side}
	local b = W.launch(w,kind,"p",0,4,0.25,1,0,0,0,0,0,0.981,cross,0,spin)
	local lx,ly,lz = B.angularMomentum(b)
	local energy = 0.5*(lx*cross + lz*spin)
	local length = math.sqrt(lx*lx + ly*ly + lz*lz)
	local x,z = lx/length, lz/length
	for _=1,48 do
		W.step(w)
		expect.eq(w.contacts,0)
		local a,c,d = B.angularMomentum(b)
		expect.near(a,lx,1e-11)
		expect.near(c,ly,1e-11)
		expect.near(d,lz,1e-11)
		expect.near(0.5*(a*b.wx+c*b.wy+d*b.wz),energy,1e-10)
		-- Rodrigues' formula for the long axis rotating around L.
		local angle = w.time*length/b.Ix
		local cos,sin = math.cos(angle),math.sin(angle)
		expect.near(b.r13,x*z*(1-cos),1e-10)
		expect.near(b.r23,-x*sin,1e-10)
		expect.near(b.r33,cos+z*z*(1-cos),1e-10)
		if cross==0 then
			expect.near(b.r11,math.cos(spin*w.time),1e-10)
			expect.near(b.r21,math.sin(spin*w.time),1e-10)
		end
	end
end

test("a free bounce conserves angular momentum and energy in both integration paths",function()
	local lone,mode = W.loneFlight,W.tune.freeTurn
	W.tune.freeTurn=1
	local ok,err=pcall(function()
		for _,fast in ipairs{false,true} do
			W.loneFlight=fast
			for _,kind in ipairs{"kubb","baton","king"} do
				for _,side in ipairs{"A","B"} do
					flight(kind,side,11.45,27.79)
					flight(kind,side,-10,-69)
					flight(kind,side,0,25)
					flight(kind,side,10,0)
				end
			end
		end
	end)
	W.loneFlight,W.tune.freeTurn=lone,mode
	if not ok then error(err,0) end
end)
