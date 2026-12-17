-- Rotate both bodies together about the face normal. Isolate the
-- collision a metre above the pitch, with gravity and air turned off.
-- On both ends of the pitch, undo the rotation and compare the first
-- transfer of linear and angular velocity on *both* pieces.
local function development()
	-- Keep test-specific tuning separate from the shared session suite.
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
	return env.tw
end

local engine = development()
local W,B,Q = engine.world,engine.body,engine.quat
local function impact(side,theta,kind,tilt,speed)
	local s,c = math.sin(theta),math.cos(theta)
	local sign=side=="A" and 1 or -1
	local w=W.new{surface="grass",stakes=false,side=side}
	w.law={g=0,drag=0}
	local k=W.addPiece(w,{id="k",kind="kubb",x=0,y=0})
	local qw,qx,qy,qz = Q.fromAxisAngle(0,1,0,theta)
	qw,qx,qy,qz = Q.mul(qw,qx,qy,qz,Q.fromAxisAngle(0,0,1,sign==1 and 0 or math.pi))
	B.setPose(k,0,0,1,qw,qx,qy,qz)
	W.wake(k)
	local a,b,f,g = Q.fromAxisAngle(1,0,0,tilt-math.pi/2)
	local m=B.new(kind)
	local dy
	if kind=="baton" then
		dy=m.ec*math.cos(tilt)+m.rc*math.abs(math.sin(tilt))+m.rim
	else
		a,b,f,g = Q.mul(a,b,f,g,Q.fromAxisAngle(0,0,1,0.64))
		B.setPose(m,0,0,0,a,b,f,g)
		dy=engine.piece.extent(m,m.r21,m.r22,m.r23)
	end
	local x,y,z=0.014,-k.hy-dy-0.0001,0.016
	local aw,ax,ay,az=Q.mul(qw,qx,qy,qz,a,b,f,g)
	local function turn(x,z) return sign*c*x+s*z,-sign*s*x+c*z end
	local px,pz=turn(x,z)
	local vx,vz=turn(speed,-speed*0.68)
	local rod=W.launch(w,kind,"b",px,sign*y,1+pz,aw,ax,ay,az,vx,sign*4,vz,0,0,0)
	local result
	w.onContact=function(_,o,other,_,load)
		if not result and other and load>0 then
			result={}
			for _,p in ipairs{rod,k} do
				for _,key in ipairs{"v","w"} do
					local X,Y,Z=p[key.."x"],p[key.."y"],p[key.."z"]
					result[#result+1]=sign*(c*X-s*Z)
					result[#result+1]=sign*Y
					result[#result+1]=s*X+c*Z
				end
			end
		end
	end
	W.step(w)
	expect.truthy(result and result[8]>0,"a positive impulse on the target")
	return result
end

for _,kind in ipairs{"baton","kubb"} do
	for _,tilt in ipairs{0,0.18,0.45} do
		test("rotating a free "..kind.." impact at tilt "..tilt.." preserves both spins",function()
			for _,speed in ipairs{1,6} do
				local ref = impact("A",0,kind,tilt,speed)
				for _,side in ipairs{"A","B"} do
					for _,deg in ipairs{0,13,29,45,90,134} do
						local actual = impact(side,math.rad(deg),kind,tilt,speed)
						for i,v in ipairs(actual) do
							expect.near(v,ref[i],1e-8,side.." roll "..deg.." component "..i)
						end
					end
				end
			end
		end)
	end
end

-- Five equal masses in contact, far from turf, no gravity or rebound.
-- With zero initial overlap a position-only trigger never extended the
-- solve. The leading and trailing speeds were 0.294 and 0.133 m/s.
-- Every piece should move at the common centre-of-mass speed, 1/5 m/s.
test("carry a compressive impulse through touching wood inside slop",function()
	local model = development()
	local world = model.world
	local t = world.tune
	t.restitutionSpeed,t.islands,t.dt = 100,0,1/960
	for _,side in ipairs{"A","B"} do
		local sign = side=="A" and 1 or -1
		local w = world.new{surface="grass",stakes=false,side=side}
		w.law = {g=0,drag=0}
		local row = {}
		for i=1,5 do
			local k = world.addPiece(w,{id="k"..i,kind="kubb",x=0,y=4+sign*0.070*(i-1)})
			model.body.setPose(k,k.x,k.y,1,1,0,0,0)
			world.wake(k)
			row[i] = k
		end
		row[1].vy = sign
		world.step(w)
		local speed = 0
		for _,k in ipairs(row) do
			expect.near(k.vy,sign/5,0.002,k.id)
			speed = speed+k.vy
		end
		expect.near(speed,sign,1e-9,"total momentum")
	end
end)

-- One contact substep from drill 56020B/18. The incoming kubb spans
-- two lying pieces. At 10 micrometres lower, a trial impulse on the
-- far one used to start a rebound even after the solve withdrew it.
-- The near kubb takes the blow and in turn pushes the far one.
test("an abandoned impulse cannot transfer a drill hit to the farther kubb",function()
	local W = development().world
	W.tune.dt,W.tune.islands,W.tune.blockSplit = 1/960,1,0
	local function strike(dz)
		local w = W.new{surface="grass",stakes=false}
		local far = W.addPiece(w,{id="far",kind="kubb",x=2.08052438,y=4.27680715,z=0.0349998,
			qw=-0.44263897,qx=-0.44263981,qy=0.55142472,qz=0.5514268})
		local near = W.addPiece(w,{id="near",kind="kubb",x=2.08463563,y=4.2041753,z=0.03499841,
			qw=-0.07696744,qx=0.70291517,qy=-0.07701682,qz=-0.70289024})
		local drill = W.launch(w,"kubb","drill",2.08776142,4.16240564,0.10759455+dz,
			0.39918442,-0.58548778,0.42054945,0.56656334,
			0.035313,0.185796,-0.314311,-4.910223,11.725932,-5.713404)
		w.firstContact = {with="ground"}
		local direct,relay = 0,0
		w.onContact = function(_,a,b,_,net)
			if not b then return end
			expect.truthy(net>0,"every reported wood contact carries pressure")
			if a==drill or b==drill then
				expect.eq(a==drill and b.id or a.id,near.id,"no direct touch on the far kubb")
				direct = direct+net
			else
				relay = relay+net
			end
		end
		W.step(w)
		expect.eq(w.firstHit and w.firstHit.with,near.id,"first wood")
		expect.truthy(near.touched and far.touched and relay>0,"pressure reaches the far kubb through the near one")
		expect.near(direct,0.102,0.001,"net normal impulse in N s")
		return direct
	end
	expect.near(strike(-0.000010),strike(0),0.0001,"impulse across a 10 micrometre shift")
end)
