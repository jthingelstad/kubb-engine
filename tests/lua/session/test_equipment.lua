-- The opt-in set. Check the actual mesh, contact witnesses and mass
-- integrals without relying on a particular throw or knockdown count.
import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local body,piece,wood,collide = tw.body,tw.piece,tw.wood,tw.collide
local sqrt,sin,cos,abs = math.sqrt,math.sin,math.cos,math.abs
local C = collide.C

local function equipment(name,fn)
	test("equipment: "..name,function()
		local t = body.tune
		local old = {t.rounded,t.crown,t.profileInertia,t.realWeights,t.batonRim}
		t.rounded,t.crown,t.profileInertia,t.realWeights = 1,1,1,0
		local ok,err = pcall(fn)
		collide.reset()
		t.rounded,t.crown,t.profileInertia,t.realWeights,t.batonRim = table.unpack(old)
		if not ok then error(err,0) end
	end)
end

local function vertex(m,i) return table.unpack(m.positions,3*i+1,3*i+3) end

equipment("all nine tips and the exposed grooves are closed, outward and on the collision surface",function()
	local b,m = body.new("king"),wood.piece("king").mesh
	local p = tw.web.json.decode(kubbCall("wood.geometry","{}")).king
	expect.eq(p.crownDepth,b.crown.depth)
	expect.eq(p.crownGroove,b.crown.groove)
	expect.eq(p.crownTip,b.crown.tip)
	local prev,valleys = -1,0
	for _,q in ipairs(p.crownProfile) do
		local u,v = q[1],q[2]
		expect.truthy(u>prev and v>=0 and v<=1)
		local x,z = (u-0.5)*p.w,b.hz-v*p.crownDepth
		expect.near(piece.distance(b,x,0,z),0,1e-9)
		if v==1 then
			valleys = valleys+1
			expect.near(abs(x),p.crownGroove,1e-9)
		end
		prev = u
	end
	expect.eq(valleys,2)
	expect.eq(p.crownProfile[1][1],0)
	expect.eq(prev,1)
	local vertices,edges = {},{}
	for i=0,#m.positions//3-1 do
		local x,y,z = vertex(m,i)
		expect.near(piece.distance(b,x,y,z),0,1e-10)
		vertices[i] = string.format("%d,%d,%d",math.floor(x*1e6+0.5),math.floor(y*1e6+0.5),math.floor(z*1e6+0.5))
	end
	for i=1,#m.indices,3 do
		local x,y,z = vertex(m,m.indices[i])
		local u,v,w = vertex(m,m.indices[i+1])
		local a,c,d = vertex(m,m.indices[i+2])
		local g,nx,ny,nz = piece.distance(b,(x+u+a)/3,(y+v+c)/3,(z+w+d)/3)
		expect.truthy(g<=1e-10 and g> -0.0001,"facet error "..g)
		local dot = nx*((v-y)*(d-z)-(w-z)*(c-y))+ny*((w-z)*(a-x)-(u-x)*(d-z))+nz*((u-x)*(c-y)-(v-y)*(a-x))
		expect.truthy(dot>0,"inward or degenerate face")
		for j=0,2 do
			local a,b = vertices[m.indices[i+j]],vertices[m.indices[i+(j+1)%3]]
			expect.truthy(a~=b and not edges[a.." "..b],"duplicate edge")
			edges[a.." "..b] = b.." "..a
		end
	end
	for _,reverse in pairs(edges) do expect.truthy(edges[reverse],"open seam at "..reverse) end
	local outer = b.hx-b.endRadius-p.crownTip/2
	for i=-1,1 do
		for j=-1,1 do expect.near(piece.distance(b,i*outer,j*outer,b.hz),0,1e-10) end
	end
end)

equipment("a line crossing both grooves finds the middle tip, including a crossing of two valley bottoms",function()
	local b = body.new("king")
	local c,s,h = b.crown.groove,b.crown.slope,b.crown.depth
	for _,sign in ipairs{-1,1} do
		local d,nx,ny,nz = piece.distance(b,sign*c,sign*c,b.hz)
		expect.near(d,h*s*sqrt(2/(1+2*s*s)),1e-10)
		expect.near(piece.distance(b,sign*c-d*nx,sign*c-d*ny,b.hz-d*nz),0,1e-10)
		local t,g = piece.nearest(b,-sign*c,-sign*c,b.hz+0.001,sign*2*c,sign*2*c,0,0,1)
		expect.near(g,0.001,1e-10)
		expect.truthy(abs((2*t-1)*c)<=b.crown.tip/2)
	end
end)

equipment("a narrow block in a through cut reaches the ramp without hitting an invisible bridge",function()
	local b = body.new("king")
	local f = body.new("fixture","probe",{shape=1,hx=0.001,hy=0.001,hz=0.005,mass=1,static=true})
	local c,s = b.crown.groove,b.crown.slope
	local scale = sqrt(1+s*s)
	for _,sign in ipairs{-1,1} do
		for _,y in ipairs{0,b.hy-b.endRadius} do
			for _,gap in ipairs{-0.0001,0.0001,0.0008} do
				local x = c-0.008+f.hx
				local z = b.crown.base+(0.008+gap*scale)/s+f.hz
				body.setPose(f,sign*x,sign*y,z)
				for _,flip in ipairs{false,true} do
					collide.reset()
					collide.boxBox(flip and b or f,flip and f or b,0.0004)
					expect.eq(C.n>0,gap<0.0004)
					for i=1,C.n do
						local dir = C.A[i]==f and 1 or -1
						expect.near(C.sep[i],gap,1e-9)
						expect.near(dir*C.nx[i],sign/scale,1e-8)
						expect.near(dir*C.nz[i],s/scale,1e-8)
					end
				end
			end
		end
	end
end)

equipment("a shaft straddling a groove sees both flanks in a stable order",function()
	local b,rod = body.new("king"),body.new("baton")
	local p = b.crown
	local span = p.slope*p.depth
	local z = b.hz+sqrt(rod.r^2-span^2)
	for _,sign in ipairs{-1,1} do
		for _,across in ipairs{false,true} do
			for _,shift in ipairs{-0.0005,-1e-6,0,1e-6,0.0005} do
				local d = sign*p.groove+shift
				if across then body.setPose(rod,0,d,z,1,0,sign,0)
				else body.setPose(rod,d,0,z,1,-sign,0,0) end
				collide.reset()
				collide.capsuleBox(rod,b,0.00025)
				local paired = abs(shift)<0.0001
				expect.eq(C.n,paired and 4 or 2)
				local features = {}
				for i=1,C.n do
					local a = across and C.ny[i] or C.nx[i]
					local r = across and C.py[i] or C.px[i]
					local dir = a>0 and 1 or -1
					if paired then expect.eq(dir,i<=2 and 1 or -1)
					else expect.eq(dir,shift>0 and -1 or 1) end
					expect.near(r-C.sep[i]*a,sign*p.groove-dir*span,1e-9)
					expect.near(C.pz[i]-C.sep[i]*C.nz[i],b.hz,1e-9)
					expect.near(C.sep[i],sqrt((span+dir*shift)^2+(z-b.hz)^2)-rod.r,1e-9)
					expect.truthy(not features[C.feat[i]])
					features[C.feat[i]]=true
				end
			end
		end
	end
end)

equipment("a micrometre across the groove does not reverse the King's recoil",function()
	local world = tw.world
	for _,sign in ipairs{-1,1} do
		local last
		for _,shift in ipairs{-1e-6,0,1e-6} do
			local w = world.new {surface="grass",ground=tw.ground.build(0)}
			world.addPiece(w,{kind="king",id="king"})
			local b,r = w.byId.king,body.new("baton").r
			local p = b.crown
			local z = b.z+b.hz+sqrt(r^2-(p.slope*p.depth)^2)
			world.launch(w,"baton","rod",sign*p.groove+shift,0,z,1,-sign,0,0,0,0,-2,0,0,0)
			world.step(w)
			expect.truthy(b.touched)
			if last then expect.near(b.vx,last,0.001) end
			last = b.vx
		end
	end
end)

equipment("disk, shaft and inclined lip find wood between the grooves in both pitch frames",function()
	local b,rod = body.new("king"),body.new("baton")
	local function check(expected)
		collide.reset()
		collide.capsuleBox(rod,b,0.00025)
		expect.truthy(C.n>0 and C.n<=rod.rimN)
		local k = 1
		for i=2,C.n do if C.sep[i]<C.sep[k] then k=i end end
		expect.near(C.sep[k],expected,1e-7)
		local x,y,z = C.px[k],C.py[k],C.pz[k]
		local d,nx,ny,nz = piece.rodDistance(rod,x,y,z)
		expect.near(d,0,1e-8)
		expect.near(nx*C.nx[k]+ny*C.ny[k]+nz*C.nz[k],-1,1e-6)
		local g = C.sep[k]
		expect.near(piece.distance(b,x-g*C.nx[k],y-g*C.ny[k],z-g*C.nz[k]),0,1e-8)
	end
	for _,sign in ipairs{-1,1} do
		-- The central tip fits entirely inside the disk. The lip is clear.
		body.setPose(rod,sign*0.001,0,b.hz+rod.ec+rod.rim)
		check(0)
		expect.eq(C.n,4)
		-- A level shaft across the teeth touches a plateau's inner edge.
		local dx = 0.015-b.crown.tip/2
		body.setPose(rod,sign*0.015,0,b.hz+sqrt(rod.r^2-dx^2),1,-sign,0,0)
		check(0)
		-- Two different teeth give local minima around this tilted lip.
		-- Compare the solver's witness to a separate dense ring sample.
		local tilt,yaw = 0.15,4.027
		local x,y,z = sign*0.021,sign*0.0234,0.152566
		local a,c = sign*cos(yaw),sign*sin(yaw)
		local u,v,w = a*sin(tilt),c*sin(tilt),cos(tilt)
		body.setPose(rod,x+rod.ec*u,y+rod.ec*v,z+rod.ec*w,1+w,-v,u,0)
		local best = math.huge
		for i=1,4096 do
			local t = i*math.pi/2048
			local p,q = rod.rc*cos(t),rod.rc*sin(t)
			local gap = piece.distance(b,x+p*a*w-q*c,y+p*c*w+q*a,z-p*sin(tilt))-rod.rim
			best = math.min(best,gap)
		end
		expect.truthy(best>0 and best<0.0001)
		check(best)
	end
end)

-- Independent check by summing signed tetrahedra from the actual mesh.
-- Rounded arcs are drawn as chords. The baton's 32 sides have the
-- largest volume error, 0.7%. The analytic profiles have no chord loss.
local function second(a,b,c) return (a*a+b*b+c*c+a*b+a*c+b*c)/10 end
equipment("profile moments account for missing wood and scale with the selected mass",function()
	for _,kind in ipairs{"kubb","king","baton"} do
		local b,m = body.new(kind),wood.piece(kind).mesh
		local volume,first,ix,iz = 0,0,0,0
		for i=1,#m.indices,3 do
			local x,y,z = vertex(m,m.indices[i])
			local a,c,d = vertex(m,m.indices[i+1])
			local u,v,w = vertex(m,m.indices[i+2])
			local dv = (x*(c*w-d*v)+y*(d*u-a*w)+z*(a*v-c*u))/6
			volume,first = volume+dv,first+dv*(z+d+w)/4
			ix = ix+dv*(second(y,c,v)+second(z,d,w))
			iz = iz+dv*(second(x,a,u)+second(y,c,v))
		end
		local tol = kind=="baton" and 0.007 or 0.0005
		expect.near(volume/b.properties.volume,1,tol)
		expect.near(first/volume,b.properties.centerZ,1e-6)
		expect.near(ix/volume*b.m/b.Ix,1,tol)
		expect.near(iz/volume*b.m/b.Iz,1,tol)
		expect.eq(b.Iy,b.Ix)
		expect.near(body.inertia(body.kinds[kind],2*b.m),2*b.Ix,1e-12)
	end
	local rod = body.new("baton")
	body.tune.batonRim = rod.rim/2
	expect.truthy(body.new("baton").Ix>rod.Ix,"stale rim")
	local king = body.new("king")
	body.tune.crown = 0
	local uncut = body.new("king")
	expect.eq(uncut.crown,nil)
	expect.near(uncut.properties.centerZ,0,1e-12)
	expect.truthy(uncut.Ix>king.Ix,"stale crown")
	body.tune.profileInertia = 0
	local control = body.new("king")
	expect.near(control.Ix,control.m*(control.hx^2+control.hz^2)/3,1e-12)
	expect.near(piece.distance(control,king.crown.groove,0,control.hz),0,1e-12)
end)
