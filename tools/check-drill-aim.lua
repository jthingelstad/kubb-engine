-- Paired, unseen throws through the field build's player planner. Compare
-- just the marker correction. No bodies, settings or tuning from match data.
if not import then
	local loaded = {}
	function import(name)
		if loaded[name] then return end
		loaded[name] = true
		assert(loadfile(name .. ".lua"))()
	end
end
import "session/api"
import "tools/drillaim"
tw.web.session.useTune("touch")
local W, S, T, D = tw.world, tw.web.session, tw.web.throw, tw.drill
local surfaces = {grass={"day","night","tournament"}, foam={"court"}, sand={"beach"},
	grid={"neon"}, snow={"snow"}, regolith={"mars"}}
local surface = assert(arg[1])
local scenes = assert(surfaces[surface])
local old, field = tw.tune.drillaim, tw.tune.fieldaim
assert(field and field == D.tune.measuredAim and W.tune.contactMomentum == 1 and D.tune.zeroSpin == 1)
local function tap(x)
	local n = tw.plan.tune.timedPrecision
	return math.floor(x*n+0.5)/n
end
local function trial(map, i, arc, spin)
	D.tune.measuredAim = map
	local seed = 52000+i
	local side, scene = i%2==0 and "A" or "B", scenes[1+i%#scenes]
	local x, y = (i*37%83-41)*0.049, 4.11+(i*59%89)*0.04
	local px = (i*43%71-35)*0.055
	local ground = S.groundFor(seed,scene,surface)
	local s = T.new{scene=scene,surface=surface,ground=ground,throwLevel="standard"}
	T.prepare(s,{kind="toss",kubb="k",projectile="kubb",side=side,n=1,of=1,lineY=0,pieces={}})
	T.setTarget(s,x,y,false)
	T.setStance(s,px,0)
	T.setSpin(s,spin)
	T.setArc(s,arc)
	assert(s.spin==spin and math.abs(s.markerX-x)<1e-8 and math.abs(s.markerY-y)<1e-8)
	local L = T.playerLaunch(s,{back=tap(s.sol.back),releaseAngle=tap(s.sol.release),
		flickFrac=1,smoothness=1,shake=0,pull=1,how="stopped"})
	assert(L.legal and L.scatter==0)
	local w = W.new{side=side,scene=scene,surface=surface,ground=ground,stakes=false,fixtures=false}
	local b = W.launchDrill(w,"k",px,0,L.swivel,L.loft,L.speed,L.noseDown,L.rollLand,L.spin,L.wobble,L.scatter)
	W.run(w)
	local deadline = W.completion(w) ~= "rest"
	if deadline then
		local max = W.tune.maxTime
		W.tune.maxTime = max * 3
		W.run(w)
		W.tune.maxTime = max
		assert(W.completion(w) == "rest")
	end
	local dx, dy = b.x-x,b.y-y
	return math.sqrt(dx*dx+dy*dy)*100, deadline
end
local function quantile(xs, f)
	table.sort(xs)
	if f==0.5 and #xs%2==0 then return (xs[#xs//2]+xs[#xs//2+1])/2 end
	return xs[math.ceil(#xs*f)]
end
local function summary(label, rows)
	local result = {}
	for k=1,2 do
		local xs, sum, late = {}, 0, 0
		for _,row in ipairs(rows) do
			local d = row[k]
			xs[#xs+1], sum = d, sum + d
			if row[k+2] then late=late+1 end
		end
		result[k]=string.format("median %.1f mean %.1f p90 %.1f late %d",quantile(xs,0.5),sum/#xs,quantile(xs,0.9),late)
	end
	print(string.format("%s %s %d cm %s -> %s",surface,label,#rows,result[1],result[2]))
end
local all, default, neutral, fine, full = {}, {}, {}, {}, {}
for i=43,42+(tonumber(arg[2]) or 24) do
	for _,arc in ipairs{90,116,135,151,165} do
		for _,spin in ipairs{0,-0.25,0.25,-0.5,0.5,-0.75,0.75,-1,1,-2,2,-3,3} do
			local a,lateA = trial(old,i,arc,spin)
			local b,lateB = trial(field,i,arc,spin)
			local row = {a,b,lateA,lateB}
			all[#all+1]=row
			if arc==135 then default[#default+1]=row end
			local band = spin==0 and neutral or math.abs(spin)<1 and fine or full
			band[#band+1]=row
		end
	end
end
summary("all",all)
summary("default",default)
summary("neutral",neutral)
summary("fractional",fine)
summary("marks",full)
