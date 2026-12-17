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
