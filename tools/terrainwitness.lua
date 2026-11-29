-- lua5.4 tools/terrainwitness.lua [dense subdivisions (128)] [timing repetitions (200)] [seeded placement checks (0)]
-- Desktop geometry diagnostic. Positive overlap is the vertical lift that brings a
-- convex prism clear of the continuous terrain at a fixed horizontal pose/orientation.
-- Reports signed overlap, gain over the deepest box vertex, and the gap to dense
-- full-boundary sampling, all in mm. Timings are desktop CPU microseconds per body
-- at the stated pose: this allocation-heavy geometric search versus core groundField.
-- These are static witnesses. They do not define contact forces, simultaneous
-- support points, warm-start identity, or time of impact for a moving body.
local seen = {}
function import(name)
	if not seen[name] then
		seen[name] = true
		return dofile(name .. ".lua")
	end
end
import "session/api"
local session, ground, body, quat = tw.web.session, tw.ground, tw.body, tw.quat
session.useTune("pointer")
local subdivisions = math.tointeger(tonumber(arg[1] or 128))
local repeats = math.tointeger(tonumber(arg[2] or 200))
assert(subdivisions and subdivisions >= 16 and repeats and repeats >= 1)
local min, max, floor, abs = math.min, math.max, math.floor, math.abs
local bounds = ground.BOUNDS

-- The octagonal prism of core/collide (four longitudinal chamfers); square when c=0.
local function prism(b)
	local hx, hy, c = b.hx, b.hy, b.bevel
	local ring = {{hx,hy-c},{hx-c,hy},{-hx+c,hy},{-hx,hy-c},
		{-hx,-hy+c},{-hx+c,-hy},{hx-c,-hy},{hx,-hy+c}}
	if c == 0 then ring = {{hx,hy},{-hx,hy},{-hx,-hy},{hx,-hy}} end
	local bottom, top = {}, {}
	local function point(x,y,z)
		return {b.x+b.r11*x+b.r12*y+b.r13*z, b.y+b.r21*x+b.r22*y+b.r23*z,
			b.z+b.r31*x+b.r32*y+b.r33*z}
	end
	for i,p in ipairs(ring) do
		bottom[i], top[i] = point(p[1],p[2],-b.hz), point(p[1],p[2],b.hz)
	end
	local faces = {{points=bottom, nz=-b.r33, name="bottom"},{points=top, nz=b.r33, name="top"}}
	for i,p in ipairs(ring) do
		local j = i % #ring + 1
		local dx,dy = ring[j][1]-p[1],ring[j][2]-p[2]
		faces[#faces+1] = {points={bottom[i],bottom[j],top[j],top[i]},
			nz=b.r31*dy-b.r32*dx, name="side"..i}
	end
	return faces
end

local function along(a,b,t)
	return {a[1]+t*(b[1]-a[1]), a[2]+t*(b[2]-a[2]), a[3]+t*(b[3]-a[3])}
end

-- Clip in XY, keeping Z by affine edge interpolation. No division by the vertical
-- component of a face normal, even if the piece lies almost exactly on its side.
local function clip(poly, axis, bound, keepGreater)
	local out, prev = {}, poly[#poly]
	for _,p in ipairs(poly) do
		local inside = (p[axis] >= bound and keepGreater) or (p[axis] <= bound and not keepGreater)
		local wasInside = (prev[axis] >= bound and keepGreater) or (prev[axis] <= bound and not keepGreater)
		if inside ~= wasInside then
			out[#out+1] = along(prev,p,(bound-prev[axis])/(p[axis]-prev[axis]))
		end
		if inside then out[#out+1] = p end
		prev = p
	end
	return out
end

-- Fine nodes align to the coarse lattice. If a projected face intersects the extent
-- of any print, subdivide its whole bounding box to 2 cm. Extra grid cuts in
-- unaffected cells preserve bilinearity, including the clamped continuation outside.
local function stepFor(view,x0,y0,x1,y1)
	local coarse = ground.H_STEP
	if view.flip then x0,x1,y0,y1 = -x1,-x0,8-y1,8-y0 end
	for _,p in ipairs(view.G.footprints or {}) do
		local fine = coarse/5
		if x1 >= p.x0 and x0 <= p.x0+(p.nx-1)*fine and y1 >= p.y0 and y0 <= p.y0+(p.ny-1)*fine then
			return fine
		end
	end
	return coarse
end

local function witness(b,view)
	local best = {depth=-math.huge, vertices=-math.huge, cells=0, fine=0, faces=0}
	local function sample(p)
		return ground.at(view,p[1],p[2])-p[3]
	end
	local function consider(p,depth,face)
		if depth > best.depth then best.depth,best.p,best.face = depth,p,face end
	end
	for _,face in ipairs(prism(b)) do
		if face.nz < 0 then
			local x0,y0,x1,y1 = math.huge,math.huge,-math.huge,-math.huge
			for _,p in ipairs(face.points) do
				x0,y0,x1,y1 = min(x0,p[1]),min(y0,p[2]),max(x1,p[1]),max(y1,p[2])
				local value = sample(p)
				best.vertices = max(best.vertices,value)
				consider(p,value,face.name)
			end
			local step = stepFor(view,x0,y0,x1,y1)
			best.faces = best.faces + 1
			for ix=floor((x0-bounds.x0)/step),floor((x1-bounds.x0)/step) do
				local left = bounds.x0+ix*step
				local strip = clip(clip(face.points,1,left,true),1,left+step,false)
				for iy=floor((y0-bounds.y0)/step),floor((y1-bounds.y0)/step) do
					local lower = bounds.y0+iy*step
					local poly = clip(clip(strip,2,lower,true),2,lower+step,false)
					if #poly > 0 then
						best.cells = best.cells + 1
						if step < ground.H_STEP then best.fine=best.fine+1 end
						-- A bilinear height minus a plane has a saddle or is affine.
						-- Its maximum on this clipped cell lies on its boundary. Each
						-- edge gives a quadratic with at most one interior maximum.
						local prev = poly[#poly]
						local h0 = sample(prev)
						for _,p in ipairs(poly) do
							local h1,mid = sample(p),sample(along(prev,p,0.5))
							consider(p,h1,face.name)
							local a = 2*(h0+h1-2*mid)
							local linear = h1-h0-a
							if a < 0 and linear > 0 and linear < -2*a then
								local q = along(prev,p,-linear/(2*a))
								consider(q,sample(q),face.name)
							end
							prev,h0 = p,h1
						end
					end
				end
			end
		end
	end
	return best
end

-- Independent lower bound: sample the actual *whole boundary*, including upward and
-- vertical faces, by barycentric coordinates on triangle fans. No grid, clipping,
-- downward-face cull or polynomial extremization. Include every edge and vertex.
local function dense(b,view,n)
	local highest = -math.huge
	for _,face in ipairs(prism(b)) do
		local points = face.points
		local a = points[1]
		for f=2,#points-1 do
			local p,q = points[f],points[f+1]
			for i=0,n do
				local t=i/n
				local x,y,z=a[1]+t*(p[1]-a[1]),a[2]+t*(p[2]-a[2]),a[3]+t*(p[3]-a[3])
				for j=0,n-i do
					local u=j/n
					local h=ground.at(view,x+u*(q[1]-a[1]),y+u*(q[2]-a[2]))
					highest=max(highest,h-(z+u*(q[3]-a[3])))
				end
			end
		end
	end
	return highest
end

local function timing(f)
	collectgarbage()
	local t=os.clock()
	for _=1,repeats do f() end
	return (os.clock()-t)*1e6/repeats
end

local function check(label,b,V)
	local hit=witness(b,V)
	-- Independent membership check against the local half-space inequalities.
	local dx,dy,dz=hit.p[1]-b.x,hit.p[2]-b.y,hit.p[3]-b.z
	local lx=abs(b.r11*dx+b.r21*dy+b.r31*dz)
	local ly=abs(b.r12*dx+b.r22*dy+b.r32*dz)
	local lz=abs(b.r13*dx+b.r23*dy+b.r33*dz)
	assert(abs(max(lx-b.hx,ly-b.hy,lz-b.hz,lx+ly-b.hx-b.hy+b.bevel))<1e-11,
		label.." witness off box surface")
	assert(abs(ground.at(V,hit.p[1],hit.p[2])-hit.p[3]-hit.depth)<1e-12)
	local sampled=dense(b,V,subdivisions)
	local delta=hit.depth-sampled
	assert(delta >= -1e-11 and delta <= 0.0001*128/subdivisions,label.." dense error "..delta)
	local reference=timing(function() tw.collide.reset(); tw.collide.groundField(b,0.001,V) end)
	local exact=timing(function() witness(b,V) end)
	print(string.format("%-19s %s %7s %2d %3d %3d %10.5f %9.5f %9.5f %8.1f %7.2f",
		label,V.flip and "B" or "A",hit.face,hit.faces,hit.cells,hit.fine,hit.depth*1e3,
		(hit.depth-hit.vertices)*1e3,delta*1e3,exact,reference))
	return hit
end

local start = {year=2026,month=11,day=20,hour=12,min=0}
local function sceneWorld(side)
	local s=session.new(session.sceneOptions{mode="match",scene="beach",seed=1038,first=side,start=start})
	return tw.world.new{surface=s.ts.surface,ground=s.m.ground,scene="beach",side=side,pieces=s.ts.items}
end
print("case                side    face  n cell 2cm    lift_mm vertex_mm  dense_mm exact_us core_us")
local world=sceneWorld("A")
local A,B=world.gv.G.views.A,world.gv.G.views.B
local a=check("match1038-b4",world.byId.b4,A)
local wB=sceneWorld("B")
local b=check("match1038-b4",wB.byId.b4,wB.gv)
assert(a.depth-a.vertices>0.00013 and abs(a.depth-b.depth)<1e-12,"original crest in both frames")
local function paired(label,x,y,z,rotation,expectedFace,expectedFine)
	local box=body.new("kubb","probe")
	body.setPose(box,x,y,z,table.unpack(rotation))
	z=tw.world.restZ(box,A)
	local original=check(label,box,A)
	body.setPose(box,-x,8-y,z,quat.mul(0,0,0,1,table.unpack(rotation)))
	local mirrored=check(label,box,B)
	assert(abs(original.depth-mirrored.depth)<1e-12,"half turn changed overlap")
	if expectedFace then assert(original.face==expectedFace,label.." face: "..original.face) end
	if expectedFine then assert(original.fine>0 and mirrored.fine>0) end
	return original
end
local p=A.G.footprints[3]
local heelX,heelY=p.x-0.060*p.fx,p.y-0.060*p.fy
local z=ground.at(A,heelX,heelY)
-- The trailing lip of print three passes between the vertices. One pose loads
-- the local bottom, one the top, one the broad side; identical geometry in B.
local rimX,rimY=heelX-0.060,heelY-0.012
local upright=paired("print-lip-upright",rimX,rimY,z,{1,0,0,0},"bottom",true)
local inverted=paired("print-lip-inverted",rimX,rimY,z,{0,1,0,0},"top",true)
local side=paired("print-lip-side",heelX-0.072,heelY,z,{0.5,0.5,0.5,0.5},"side6",true)
assert(upright.depth-upright.vertices>0.001 and abs(inverted.depth-upright.depth)<1e-12)
assert(side.depth-side.vertices>0.0025)
paired("heel-oblique",heelX,heelY,z,{quat.fromAxisAngle(0.6,0.8,0,1.27)},nil,true)
paired("heel-on-chamfer",heelX,heelY,z,{math.sqrt(0.5),-0.5,0.5,0},"side1",true)
paired("almost-side",heelX,heelY,z,{quat.fromAxisAngle(0,1,0,math.pi/2-1e-10)},nil,true)
paired("grid-perimeter",bounds.x1,bounds.y0,z,{quat.fromAxisAngle(0,1,0,0.31)})

-- Positive X/Y gradients on the base, with a strict quadratic maximum halfway
-- along the NE chamfer (inside the same 10 cm cell). Sampling only clipped polygon
-- vertices misses this one. The answer follows directly from the manufactured H.
local field=ground.build(0,{}, {})
local nx=math.floor((bounds.x1-bounds.x0)/ground.H_STEP+0.5)+1
for i=1,#field.H do
	local x=bounds.x0+(i-1)%nx*ground.H_STEP
	local y=bounds.y0+floor((i-1)/nx)*ground.H_STEP
	field.H[i]=0.3*(0.5+x)*(y-4+0.5)
end
local box=body.new("kubb","chamfer")
body.setPose(box,0,4,box.hz,1,0,0,0)
local midpoint=box.hx-box.bevel/2
local edge=witness(box,field.views.A)
assert(abs(edge.p[1]-midpoint)<1e-10 and abs(edge.p[2]-4-midpoint)<1e-10)
assert(abs(edge.depth-0.3*(0.5+midpoint)^2)<1e-12 and edge.depth>edge.vertices)
print(string.format("analytic chamfer edge: exact %.9f mm, %.9f mm above vertices",
	edge.depth*1000,(edge.depth-edge.vertices)*1000))

-- Compare normal placement to the independent clipped-cell answer at unseated
-- initial poses. Math.random here drives this desktop measuring tool only.
local count=math.tointeger(tonumber(arg[3] or 0))
assert(count and count>=0)
if count>0 then
	local G=ground.get(1038,"beach","sand")
	math.randomseed(2127)
	local worst,nonvertex=0,0
	for i=1,count do
		local b=body.new(i%5==0 and "king" or "kubb","sample")
		if i%7==0 then b.bevel=0 end
		local axis=math.random()*2*math.pi
		local phase=i%6
		local angle
		if phase==0 then angle=math.pi
		elseif phase==1 then angle=0
		elseif phase==2 then angle=math.pi/2
		else angle=math.random()*math.pi end
		if phase==3 then angle=0.02*math.random() end
		local print=G.footprints[1+i%6]
		local x=print.x+(math.random()-0.5)*0.4
		local y=print.y+(math.random()-0.5)*0.4
		local V=i%2==0 and G.views.A or G.views.B
		if V.flip then x,y=-x,8-y end
		local yaw=math.random()*2*math.pi
		body.setPose(b,x,y,0,quat.mul(math.cos(yaw/2),0,0,math.sin(yaw/2),
			quat.fromAxisAngle(math.cos(axis),math.sin(axis),0,angle)))
		tw.world.restZ(b,V)
		local hit=witness(b,V)
		worst=max(worst,abs(hit.depth))
		if hit.depth-hit.vertices>1e-9 then nonvertex=nonvertex+1 end
		assert(abs(hit.depth)<1e-9,string.format("placement %d residual %.12g m",i,hit.depth))
	end
	print(string.format("terrain 1038 pose seed 2127: %d placements, %d nonvertex, worst %.12g m",
		count,nonvertex,worst))
end
