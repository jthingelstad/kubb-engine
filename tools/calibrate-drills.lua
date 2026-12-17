-- From a field bundle, with the native Apple math runner. A worker prints
-- raw endpoints in the launch frame. No aim estimate enters these throws.
if not import then
	local loaded = {}
	function import(name)
		if loaded[name] then return end
		loaded[name] = true
		assert(loadfile(name .. ".lua"))()
	end
end
import "session/api"
tw.web.session.useTune("touch")
local W, S, F, D = tw.world, tw.web.session, tw.flight, tw.drill
assert(W.tune.airSplit == 1 and W.tune.groundSplit == 1 and tw.body.tune.rounded == 1)
assert(W.tune.contactMomentum == 1 and D.tune.zeroSpin == 1)
local scenes = {grass={"day","night","tournament"}, foam={"court"}, sand={"beach"},
	grid={"neon"}, snow={"snow"}, regolith={"mars"}}
local surface = assert(arg[1])
local fine = surface=="detail"
if fine then surface="grass" end
local choices = assert(scenes[surface])
local start, workers = tonumber(arg[2]) or 1, tonumber(arg[3]) or 1
local spins = {-66,-44,-22,-16.5,-11,-5.5,0,5.5,11,16.5,22,44,66}
local lofts = {7,17,26,32,37,42,47,52,57}
local ranges = {1.5,3,4.5,6,7.5,9,11,13}
-- On grass two adjacent approaches can hit different corners. Sample
-- more finely there, especially the carries used near the centre line.
if fine then
	ranges={1.5,2,2.5,2.75}
	for k=24,44 do ranges[#ranges+1]=k/8 end
	for k=23,32 do ranges[#ranges+1]=k/4 end
	for _,r in ipairs{9,11,13} do ranges[#ranges+1]=r end
end
local per = fine and 12 or 32
local function rest(scene, seed, side, loft, R, heading, spin)
	local law = tw.scenes.get(scene).law
	local speed = F.speedForCarry(R, math.rad(loft), F.tune.handHeight - D.tune.landZ, F.tune.dragK.kubb, law)
	local w = W.new{scene=scene, surface=surface, side=side, ground=S.groundFor(seed,scene,surface),
		stakes=false, fixtures=false}
	local b = W.launchDrill(w,"k",0,0,heading,loft,speed,D.noseFor(loft),0,spin,0,0)
	W.run(w)
	if W.completion(w) ~= "rest" then
		-- Extend the observation in this worker only. A deadline position
		-- is never used as a resting point.
		local old = W.tune.maxTime
		W.tune.maxTime = old * 3
		W.run(w)
		W.tune.maxTime = old
		io.stderr:write(string.format("%s %d %s %.12g %.12g %.12g %.12g %.3f\n",
			scene,seed,side,loft,R,heading,spin,w.time))
		assert(W.completion(w) == "rest", "unresolved landing")
	end
	local sn, cs = math.sin(heading), math.cos(heading)
	return b.x*sn+b.y*cs-R, b.x*cs-b.y*sn
end
local cell = 0
for _, spin in ipairs(spins) do
	-- Whole steps retain their marked speeds, through the same continuous
	-- launch mapping used by the player and the computer.
	local rate = D.body(1,1,spin,{},47).spin
	for _, loft in ipairs(lofts) do
		for _, r in ipairs(ranges) do
			cell = cell + 1
			if (cell-start) % workers == 0 then
				for i=0,per-1 do
					-- Independent of the later evaluation pitches. Spread the
					-- carries, headings and lofts across each cell.
					local seed = (fine and 32000 or 31000)+i
					local id = choices[1+(i+cell)%#choices]
					local carry = r+((i+0.5)/per-0.5)*(fine and 0.14 or 0.8)
					local angle = loft+(((i*5)%per+0.5)/per-0.5)*(fine and 0.5 or 3)
					local heading = (((i*7)%per+0.5)/per-0.5)*(fine and 0.14 or 0.8)
					local a,b = rest(id,seed,i%2==0 and "A" or "B",angle,carry,heading,rate)
					print(string.format("%g %d %g %.8f %.8f",spin,loft,r,a,b))
				end
			end
		end
	end
end
