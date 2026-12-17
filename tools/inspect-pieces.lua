-- lua5.4 tools/inspect-pieces.lua > build/pieces.html
local loaded = {}
function import(k)
	if not loaded[k] then loaded[k] = true; assert(loadfile(k..".lua"))() end
end
import "session/api"
tw.web.session.useTune("pointer")
-- Keep just the original Kubb for the end-view comparison. Every current
-- mass, moment, drawing and contact sample comes from the offline build.
local old = tw.body.new("kubb")
import "tools/development-profile"
local wood,body = tw.wood,tw.body
local data = { pieces = wood.geometry(), legacy = {cut=old.bevel} }
local function mesh(m)
	-- micrometres, centred on the body's local origin
	local p = {}
	for i,v in ipairs(m.positions) do p[i] = math.floor(v*1e6+0.5) end
	return {p=p,i=m.indices}
end
for kind,p in pairs(data.pieces) do
	p.outline = nil
	p.draw = mesh(wood.piece(kind).mesh)
	if kind=="king" then p.contact=mesh(wood.kingEnvelope()) end
	local k=body.kinds[kind]
	p.lo,p.hi=k.minMass,k.maxMass
end
-- Roll a lying Kubb about its long axis. Sample the actual ground contacts
-- of both solvers, independent of the mesh. Coordinates in the end view.
local function supports(b)
	local q,C=tw.quat,tw.collide.C
	local samples={}
	local a,x,y,z=q.fromAxisAngle(1,0,0,math.pi/2)
	for deg=0,90 do
		local w,i,j,k=q.fromAxisAngle(0,1,0,-math.rad(deg))
		body.setPose(b,0,0,0,q.mul(w,i,j,k,a,x,y,z))
		local height=-body.lowestZ(b)
		b.z=height
		tw.collide.reset()
		tw.collide.groundBox(b,1e-7)
		local left,right=math.huge,-math.huge
		for n=1,C.n do left,right=math.min(left,C.px[n]),math.max(right,C.px[n]) end
		assert(left<=right)
		samples[deg+1]={height,left,right}
	end
	return samples
end
data.support=supports(body.new("kubb"))
data.old=supports(old)
local file=assert(io.open("tools/inspect-pieces.html"))
local template=file:read("a")
file:close()
io.write((template:gsub("__ENGINE_DATA__",function() return tw.web.json.encode(data) end)))
