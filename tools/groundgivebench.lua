-- Ordinary dial throw in a seeded match. For an inkast, first play the
-- opening batons the same way. Time only the requested throw and its replay.
-- node tools/groundgivebench.mjs [on|off] [day|beach] [baton|inkast]
local session, world = tw.web.session, tw.world
session.useTune("pointer")
if mode == "off" then world.tune.grassStiffness = 0 end

local function release(s)
	local sol = s.ts.sol
	local back = (sol.powerLo + sol.powerHi) / 2
	local function sweep(from, to, speed)
		local step = (to > from and 1 or -1) * speed / 60
		while from ~= to do
			from = from + step
			if (step > 0 and from > to) or (step < 0 and from < to) then from = to end
			local o = s:frame { dt = 1/60, arm = from }
			if o.action then return o end
		end
	end
	for _, a in ipairs { 0, -5 } do s:frame { dt = 1/60, arm = a } end
	local o = sweep(-5, -back, 400) or sweep(-back, sol.release, 2400)
	if o then return o end
	for _ = 1, 8 do
		o = s:frame { dt = 1/60, arm = sol.release }
		if o.action then return o end
	end
	error("meter did not release")
end

local s = session.new(session.sceneOptions {
	mode = "match", scene = scene, seed = 77, first = "A",
	start = { year = 2026, month = 11, day = 29, hour = 12, min = 0 },
})
if kind == "inkast" then
	for _ = 1, 32 do
		local n = s:need()
		if n.kind == "throw" and n.setup.projectile == "kubb" then break end
		assert(n.kind == "throw", n.kind)
		release(s)
	end
	assert(s:need().setup.projectile == "kubb", "no inkast")
end

local before = s:snapshot()
local makePlayback = tw.playback.new
local observed, x0, y0
tw.playback.new = function(w, ...)
	if w.projectile then observed, x0, y0 = w, w.projectile.x, w.projectile.y end
	return makePlayback(w, ...)
end
local t0 = now()
local action = release(s).action
local elapsed = now() - t0
local w, b = observed, observed.projectile
local cells, peak = 0, 0
local G = w.gv and w.gv.G
if G and G.wear then
	for _, level in pairs(G.wear) do cells, peak = cells + 1, math.max(peak, 2 * level) end
end
local r = session.restore(before, nil, { strict = true })
local t1 = now()
assert(r:apply(action).ok)
local replay = now() - t1
assert(r:snapshot() == s:snapshot() and session.restore(s:snapshot(), nil, { strict = true }):hash() == s:hash())
print(("%s %s seed 77 %s, %.2f ms, replay %.2f ms, first %.5f s, travel %.5f m, rest %.5f s, awake %s, end (%.5f,%.5f,%.5f), %d worn nodes up to %d mm, hash %s")
	:format(scene, kind, mode, elapsed, replay, w.firstContact.t, math.sqrt((b.x-x0)^2+(b.y-y0)^2),
		w.time, tostring(b.awake), b.x,b.y,b.z, cells, peak, s:hash()))
