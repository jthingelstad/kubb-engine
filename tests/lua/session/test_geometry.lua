-- A real session on the unreleased geometry. No profile survives a test.
import "session/api"
import "session/session"
tw.web.session.useTune("pointer")
local body, world, piece, collide, C = tw.body, tw.world, tw.piece, tw.collide, tw.collide.C
local abs, sqrt, cos, sin = math.abs, math.sqrt, math.cos, math.sin
local function profile(name, fn)
	test("piece geometry: "..name, function()
		local old = body.tune.rounded
		body.tune.rounded = 1
		collide.reset()
		local ok, err = pcall(fn)
		body.tune.rounded = old
		collide.reset()
		if not ok then error(err,0) end
	end)
end

profile("profile, rules, support and drawing use the same sizes", function()
	local wire = tw.web.json.decode(kubbCall("wood.geometry","{}"))
	local v = tw.web.json.decode(kubbCall("engineVersion",""))
	local advertised
	for _,s in ipairs(v.features) do if s == "pieceGeometry" then advertised = true end end
	expect.truthy(advertised)
	expect.eq(wire.kubb.w,tw.pitch.kubbSide)
	expect.eq(wire.kubb.h,tw.pitch.kubbLong)
	expect.eq(wire.king.w,tw.pitch.kingSide)
	expect.eq(wire.baton.length,tw.pitch.batonLength)
	expect.eq(wire.baton.r,tw.flight.tune.batonRadius)
	expect.eq(wire.stake.r,tw.pitch.stakeRadius)
	expect.eq(wire.stake.length,world.tune.stakeHeight)
	expect.truthy(wire.stake.static and not wire.stake.mass)
	for _,kind in ipairs{"kubb","king"} do
		local b = body.new(kind)
		local p = wire[kind]
		expect.eq(b.bevel,0)
		expect.eq(b.sideRadius,p.sideRadius)
		expect.eq(b.endRadius,p.endRadius)
		expect.near(b.Ix,p.inertia[1],1e-10)
		for i,v in ipairs(p.section) do
			expect.near(piece.distance(b,v[1],v[2],0),0,1e-10)
			expect.near(piece.distance(b,p.endSection[i][1],p.endSection[i][2],b.hz),0,1e-10)
		end
	end
end)

profile("a line search returns the surface normal at the chosen point", function()
	local b = body.new("kubb")
	for _,x in ipairs{-0.12,-0.035,0,0.02,0.12} do
		for _,z in ipairs{0,b.hz,b.hz+0.001} do
			local t,d,u,v,w = piece.nearest(b,x,0.038,z,0.08,-0.014,0.003,0,1)
			local gap,nx,ny,nz = piece.distance(b,x+t*0.08,0.038-t*0.014,z+t*0.003)
			expect.eq(d,gap)
			expect.eq(u,nx)
			expect.eq(v,ny)
			expect.eq(w,nz)
		end
	end
end)

profile("every visible Kubb vertex and triangle follows its contact surface", function()
	local b,m = body.new("kubb"),tw.wood.piece("kubb").mesh
	local function pos(i) return m.positions[3*i+1],m.positions[3*i+2],m.positions[3*i+3] end
	for i=0,#m.positions//3-1 do
		expect.near(piece.distance(b,pos(i)),0,1e-10,"mesh vertex")
	end
	for t=1,#m.indices,3 do
		local a,b1,c=pos(m.indices[t])
		local d,e,f=pos(m.indices[t+1])
		local g,h,i=pos(m.indices[t+2])
		local gap,x,y,z=piece.distance(b,(a+d+g)/3,(b1+e+h)/3,(c+f+i)/3)
		expect.truthy(gap <= 1e-10 and gap > -0.0001, "facet error "..tostring(gap))
		local nx,ny,nz=(e-b1)*(i-c)-(h-b1)*(f-c),(f-c)*(g-a)-(i-c)*(d-a),(d-a)*(h-b1)-(g-a)*(e-b1)
		expect.truthy(nx*x+ny*y+nz*z>0,"nondegenerate and outward")
	end
end)

profile("45 degrees has a line of support, no resting facet, both pitch frames",function()
	local q = tw.quat
	local ow,ox,oy,oz=q.fromAxisAngle(0,1,0,math.pi/2)
	for _,side in ipairs{"A","B"} do
		for _,deg in ipairs{38.8,43,45,47,51.2} do
			local w=world.new{surface="grass",side=side,stakes=false}
			local rw,rx,ry,rz=q.fromAxisAngle(1,0,0,math.rad(deg))
			local u,i,j,k=q.mul(rw,rx,ry,rz,ow,ox,oy,oz)
			u,i,j,k=tw.frame.quat(side,u,i,j,k)
			local x,y=tw.frame.point(side,0.8,4.2)
			local b=world.addPiece(w,{kind="kubb",id="k",x=x,y=y,qw=u,qx=i,qy=j,qz=k})
			collide.reset()
			collide.groundBox(b,1e-6)
			expect.eq(C.n,2)
			for p=1,2 do expect.near(C.pz[p],0,1e-9) end
			expect.near(body.lowestZ(b),0,1e-9)
			-- Exact symmetry has no preferred direction. Do not add a kick.
			if deg ~= 45 then
				world.wake(b)
				world.run(w)
				expect.eq(world.completion(w),"rest")
				expect.truthy(math.min(abs(b.r31),abs(b.r32)) < 0.02,"rolled off "..deg)
				expect.eq(abs(b.r31)>abs(b.r32),deg<45)
			end
		end
	end
end)

local function upright(kind,x,y,z)
	local b=body.new(kind)
	body.setPose(b,x,y,z,1,0,0,0)
	return b
end

profile("support plane pruning preserves the entire contact patch", function()
	local q=tw.quat
	local fields={"feat","px","py","pz","nx","ny","nz","sep"}
	local ref={n=0,A={},B={},slot={}}
	for _,key in ipairs(fields) do ref[key]={} end
	local hits,misses=0,0
	local function check(a,b,margin)
		for _,pair in ipairs{{a,b},{b,a}} do
			local p,r=pair[1],pair[2]
			ref.n=0
			-- No separating axis supplied, so every generator is sampled.
			tw.roundcontact.pair(ref,p,r,margin)
			collide.reset()
			collide.boxBox(p,r,margin)
			expect.eq(C.n,ref.n)
			if ref.n>0 then hits=hits+1 else misses=misses+1 end
			for j=1,ref.n do
				for _,key in ipairs(fields) do expect.eq(C[key][j],ref[key][j],key) end
			end
		end
	end
	-- The +X side joins the last and first columns. Exercise both
	-- ends there at the usual resolution, at 32 columns and beyond
	-- the support mask's capacity. Compare every witness in order.
	for _,segments in ipairs{piece.segments,7,8} do
		local a,b = upright("kubb",0,0,0.075),upright("kubb",0,0,0.075)
		local original = piece.segments
		piece.segments = segments
		a.ring,b.ring = piece.ring(a,a.endRadius),piece.ring(b,b.endRadius)
		piece.segments = original
		for _,sign in ipairs{-1,1} do
			body.setPose(b,2*a.hx,0.012,a.z+sign*0.04,q.fromAxisAngle(0,1,0,sign*0.017))
			check(a,b,0.002)
			expect.truthy(C.n > 0)
		end
	end
	-- A line of wood at slight angles exercises nearly parallel
	-- tangents. More general orientations stress the patch cutoff.
	local rng=tw.autothrow.rng(6253)
	local function rand() return 2*rng.next()-1 end
	local function turn(scale)
		local x,y,z=rand(),rand(),rand()
		local n=sqrt(x*x+y*y+z*z)
		return q.fromAxisAngle(x/n,y/n,z/n,scale*rand())
	end
	for _,kind in ipairs{"king","kubb"} do
		local a,b=body.new("kubb"),body.new(kind)
		for i=0,119 do
			local t=math.rad(i*13)
			local gap=0.002*((i%9)-4)
			body.setPose(a,0,4,0.075,q.fromAxisAngle(0,1,0,t))
			body.setPose(b,(a.hx+b.hx+gap)*cos(t),(a.hx+b.hx+gap)*sin(t)+4,
				0.075+(i%7)*0.019,q.fromAxisAngle(1,0,0,3*t))
			check(a,b,0.002)
		end
		local scales={1e-6,0.001,0.1,math.pi}
		local margins={0.002,0.012,0.0001}
		for i=1,320 do
			local scale,margin=scales[i%4+1],margins[i%3+1]
			body.setPose(a,0,4,0.075,turn(scale))
			body.setPose(b,a.hx+b.hx+rand()*margin*2,4+rand()*0.07,0.075+rand()*0.095,turn(scale))
			check(a,b,margin)
		end
	end
	expect.truthy(hits>0 and misses>0)
end)

profile("each friction lever reaches its own surface", function()
	local a=upright("kubb",0,0,0.075)
	for _,gap in ipairs{0.002,-0.001} do
		-- Offset sideways so the routine takes samples from both objects.
		local b=upright("kubb",2*a.hx+gap,0.005,a.z)
		for _,order in ipairs{{a,b},{b,a}} do
			local p,q=order[1],order[2]
			collide.reset()
			collide.boxBox(p,q,0.003)
			expect.truthy(C.n>0)
			local forward,reverse=false,false
			for i=1,C.n do
				if C.feat[i]<512 then forward=true else reverse=true end
				local x,y,z=C.px[i],C.py[i],C.pz[i]
				expect.near(C.sep[i],gap,1e-10)
				expect.near(piece.distance(p,x-p.x,y-p.y,z-p.z),0,1e-9)
				x,y,z=x-gap*C.nx[i],y-gap*C.ny[i],z-gap*C.nz[i]
				expect.near(piece.distance(q,x-q.x,y-q.y,z-q.z),0,1e-9)
			end
			expect.truthy(forward and reverse)
		end
	end
end)

profile("baton, aiming probe and neighbouring Kubb agree on diagonal contact", function()
	local a=upright("kubb",0,0,0.075)
	for deg=0,90,5 do
		local nx,ny=cos(math.rad(deg)),sin(math.rad(deg))
		local x=a.hx-a.sideRadius+a.sideRadius*nx
		local y=a.hy-a.sideRadius+a.sideRadius*ny
		for _,gap in ipairs{-0.0002,0,0.001} do
			local r=body.kinds.baton.r
			local bx,by=x+(r+gap)*nx,y+(r+gap)*ny
			local baton=upright("baton",bx,by,a.z)
			local _,d=piece.nearest(a,bx,by,0,0,0,1,-baton.hl,baton.hl)
			expect.near(d-r,gap,1e-9)
			collide.reset()
			collide.capsuleBox(baton,a,0.002)
			expect.truthy(C.n>0)
			local best=math.huge
			for i=1,C.n do best=math.min(best,C.sep[i]) end
			expect.near(best,gap,1e-7,"baton")
			local other=upright("kubb",2*x+gap*nx,2*y+gap*ny,a.z)
			collide.reset()
			collide.boxBox(other,a,0.002)
			expect.truthy(C.n>0 and C.n<=4)
			best=math.huge
			for i=1,C.n do best=math.min(best,C.sep[i]) end
			expect.near(best,gap,0.00008,"two blocks "..deg)
			collide.reset()
			collide.boxBox(other,a,0.0001)
			expect.eq(C.n==0,gap>0,"no contact across the gap")
		end
	end
end)

profile("rolling a circular rim about its axis cannot lift it off the ground", function()
	local q = tw.quat
	local b = body.new("baton")
	for _, angle in ipairs { 0, 0.1, 4.9, 5.1, 175.1, 179.9 } do
		local w,x,y,z = q.fromAxisAngle(0,1,0,math.rad(angle))
		for _, roll in ipairs { 0, math.pi/b.rimN, 1.3 } do
			body.setPose(b,0,0,0,q.mul(w,x,y,z,q.fromAxisAngle(0,0,1,roll)))
			b.z = -body.lowestZ(b) - 0.00005
			collide.reset()
			collide.groundCapsule(b,0)
			expect.truthy(C.n > 0, "missed contact at "..angle.." degrees")
			local gap = C.sep[1]
			for i=2,C.n do gap = math.min(gap,C.sep[i]) end
			expect.near(gap,body.lowestZ(b),1e-10)
		end
	end
end)

profile("a baton rocking across vertical keeps each ground slot on the same side", function()
	local q = tw.quat
	for _, n in ipairs {4,8} do
		for _, pole in ipairs {0,180} do
			local b = body.new("baton")
			b.rimN = n
			local first = {}
			for _, yaw in ipairs {0,180,90,270,0} do
				local t = math.rad(yaw)
				body.setPose(b,0,0,b.ec+b.rim-0.00005,
					q.fromAxisAngle(-sin(t),cos(t),0,math.rad(pole+0.001)))
				collide.reset()
				collide.groundCapsule(b,0,true)
				expect.eq(C.n,n)
				local seen = {}
				for i=1,n do
					local k = C.slot[i]
					local last = first[k]
					expect.truthy(not seen[k])
					seen[k] = true
					if pole == 0 then
						expect.truthy(k == 1 or (k >= 3 and k <= n+1))
					else
						expect.truthy(k == 2 or (k >= n+2 and k <= 2*n))
					end
					if last then
						expect.near(C.px[i],last[1],6e-6,"rim slot "..k.." x")
						expect.near(C.py[i],last[2],6e-6,"rim slot "..k.." y")
					else
						first[k] = {C.px[i],C.py[i]}
					end
				end
			end
		end
	end
end)

profile("a rolling baton retains its support slots across a pitch azimuth boundary", function()
	local q = tw.quat
	for _, n in ipairs {4,8} do
		local b = body.new("baton")
		b.rimN = n
		for _, angle in ipairs {89.9,90,90.1} do
			for _, delta in ipairs {-0.001,0.001} do
				local t = math.pi/n + math.rad(delta)
				body.setPose(b,0,0,0,q.fromAxisAngle(-sin(t),cos(t),0,math.rad(angle)))
				b.z = -body.lowestZ(b) - 0.00005
				collide.reset()
				collide.groundCapsule(b,0,true)
				expect.eq(C.n,angle == 90 and 2 or 1)
				expect.eq(C.slot[1],angle > 90 and 2 or 1)
				if C.n == 2 then expect.eq(C.slot[2],2) end
			end
		end
	end
end)

profile("ground probes leave a rocking baton's contact history untouched", function()
	local b = body.new("baton")
	local function probe(angle, height, track)
		body.setPose(b,0,0,height,tw.quat.fromAxisAngle(0,1,0,math.rad(angle)))
		collide.reset()
		collide.groundCapsule(b,0,track)
	end
	local z = b.ec + b.rim - 0.00005
	probe(0.001,z,true)
	probe(-0.001,z)
	local x,y,gap = C.px[1],C.py[1],C.sep[1]
	expect.eq(C.slot[1],1)
	probe(0,1)
	probe(-0.001,z,true)
	expect.eq(C.slot[1],2+b.rimN//2)
	expect.eq(C.px[1],x)
	expect.eq(C.py[1],y)
	expect.eq(C.sep[1],gap)
	probe(0,1,true)
	probe(-0.001,z,true)
	expect.eq(C.slot[1],1)
end)

profile("a rim can reach a corner the capsule alone would miss",function()
	local a = upright("kubb",0,0,0.075)
	local rod = body.new("baton")
	local z = a.z + a.hz + rod.ec + rod.rim
	for _,gap in ipairs{-0.0002,0.0002} do
		local x = a.hx + 0.010
		body.setPose(rod,x,0,z+gap,1,0,0,0)
		-- The old capsule would have over 1 mm clearance.
		expect.truthy(piece.distance(a,x,0,rod.z-rod.hl-a.z) > rod.r+0.001)
		collide.reset()
		collide.capsuleBox(rod,a,0)
		expect.eq(C.n>0,gap<0)
	end
end)

-- Place a support of each solid on the same normal, separated by a
-- prescribed gap. Neither the rim samples nor the inner capsule will
-- detect every contact in the flat disk or in the last 15 mm of shaft.
profile("baton faces and the full shaft meet a rounded corner without holes", function()
	local rod=body.new("baton")
	for _,kind in ipairs{"kubb","king"} do
		local k=upright(kind,0,0,0)
		for _,sign in ipairs{-1,1} do
			for _,gap in ipairs{-0.0001,0.0001} do
				local function check(nx,ny,nz,ax,ay,az,x,y,z)
					-- Rotate local z to the baton axis, then check the gap
					-- and normal before testing actual overlap.
					body.setPose(rod,x,y,z,1+az,-ay,ax,0)
					collide.reset()
					collide.capsuleBox(rod,k,0.002)
					expect.truthy(C.n>0)
					local j=1
					for i=2,C.n do if C.sep[i]<C.sep[j] then j=i end end
					expect.near(C.sep[j],gap,1e-7)
					expect.near(nx*C.nx[j]+ny*C.ny[j]+nz*C.nz[j],1,1e-6)
					collide.reset()
					collide.capsuleBox(rod,k,0)
					expect.eq(C.n>0,gap<0)
				end
				local r,e=k.sideRadius,k.endRadius
				local x=k.hx-r+(r-e)/sqrt(2)+e*2/3
				local y=k.hy-r+(r-e)/sqrt(2)+e*2/3
				local z=k.hz-e+e/3
				local l=rod.ec+rod.rim+gap
				for _,offset in ipairs{0,0.004,0.009,0.014,rod.rc} do
					check(2/3,2/3,1/3,sign*2/3,sign*2/3,sign/3,
						x+2*l/3+offset/sqrt(2),y+2*l/3-offset/sqrt(2),z+l/3)
				end
				local d=r+rod.r+gap
				for _,s in ipairs{rod.hl,0.130,0.133,0.135,0.137,0.140,0.142,rod.ec} do
					check(0.6,0.8,0,-0.8*sign,0.6*sign,0,
						k.hx-r+0.6*d+0.8*s,k.hy-r+0.8*d-0.6*s,0)
				end
			end
		end
	end
end)

profile("the stake and the visible meshes agree with the exported profile", function()
	local w = world.new{surface="grass"}
	local profiles = tw.wood.geometry()
	local stake = w.byId.stake1
	expect.eq(stake.r,profiles.stake.r)
	expect.near(stake.z+stake.hl+stake.r,profiles.stake.length,1e-10)
	expect.eq(stake.static,true)
	for kind,p in pairs(profiles) do
		local function key(x,y,z) return string.format("%.7f,%.7f,%.7f",x,y,z) end
		local seen = {}
		for _,v in ipairs(p.outline) do seen[key(table.unpack(v))] = true end
		local m = tw.wood.piece(kind).mesh
		for i=1,#m.positions,3 do
			expect.truthy(seen[key(table.unpack(m.positions,i,i+2))],kind)
		end
	end
end)

-- A small tilt puts the closest point on one lip, but the other lip
-- still presses on the shaft. The support must survive a change of sign.
profile("a nearly parallel baton spans a rounded face", function()
	local k,rod = upright("kubb",0,0,0),body.new("baton")
	for _,axis in ipairs{"x","y","z"} do
		for _,angle in ipairs{-0.001,0.001} do
			local ax,ay,az = sin(angle),0,cos(angle)
			if axis=="x" then ax,ay,az = az,ax,0 end
			if axis=="y" then ay,az = az,0 end
			local function check(gap,margin,n)
				local x,y = k.hx+rod.r+gap,0
				if axis=="x" then x,y=y,x end
				body.setPose(rod,x,y,0,1+az,-ay,ax,0)
				collide.reset()
				collide.capsuleBox(rod,k,margin)
				expect.eq(C.n,n)
				if n==2 then
					local p = C["p"..axis]
					expect.truthy(p[1]*p[2] < 0)
					expect.truthy(C.sep[1] < margin and C.sep[2] < margin)
				end
			end
			check(-0.0001,0,2)
			check(0,0,1)
			check(0,0.002,2)
			check(0.0021,0.002,0)
		end
	end
end)

profile("a shaft just outside the inset box keeps both rounded supports",function()
	local k,rod=upright("kubb",0,0,0),body.new("baton")
	for _,x in ipairs{-1e-6,1e-6} do
		for _,y in ipairs{-0.001,0.001} do
			body.setPose(rod,k.hx-k.sideRadius+0.0001,k.hy+rod.r-0.0001,0,
				1+sqrt(1-x*x-y*y),-y,x,0)
			collide.reset()
			collide.capsuleBox(rod,k,0.002)
			expect.eq(C.n,2)
			expect.truthy(C.pz[1]*C.pz[2]<0)
			expect.truthy(C.sep[1]<0 and C.sep[2]<0)
		end
	end
end)

profile("matching sections share points but keep independent contact slots", function()
	local a, b = body.new("kubb"), body.new("kubb")
	expect.truthy(a.ring and a.ring == b.ring)
	for _, key in ipairs({ "S", "F", "B", "N", "X", "Y", "Z" }) do
		expect.eq(#a.pw[key], 24)
		expect.truthy(a.pw[key] ~= b.pw[key])
	end
	a.pw.B[1], a.pw.S[1], a.pw.N[1] = b, 1, 2
	expect.eq(b.pw.B[1], false)
	expect.eq(b.pw.S[1], -1)
	expect.eq(b.pw.N[1], 0)
	local k = {}
	for key, v in pairs(body.kinds.kubb) do k[key] = v end
	for _, key in ipairs({ "hx", "hy", "sideRadius", "endRadius" }) do
		k[key] = k[key] + 0.0001
		local other = body.new("kubb", "other", k)
		expect.truthy(other.ring ~= b.ring)
		local expected = piece.ring(k, k.endRadius)
		for i, row in ipairs(expected) do
			for j, v in ipairs(row) do expect.eq(other.ring[i][j], v) end
		end
		b = other
	end
end)
