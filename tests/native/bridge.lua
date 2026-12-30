-- Loaded in its own engine by the desktop and web tests. A hash does not include
-- a listener's calls, the pose it saw, or how many times a slice crossed into C.
import "session/api"
import "core/bench"
tw.web.session.useTune("pointer")
local W, P = tw.world, tw.playback
assert(W.native)
local tight = ...
-- The native checksum consumes the exact snapshot bytes, even embedded NULs.
assert(tw.web.session.fnv == rawget(_G, "kubbPhysics").fnv)
for _, text in ipairs { "", "a", "Kubb", "åäö", "x\0y\255", string.rep("xyz", 8192) } do
	assert(tw.web.session.fnv(text) == tw.web.fnv(text), "snapshot checksum changed")
end
local json = tw.web.json
assert(json.encode({ x = 1, ['x"'] = 2, id = "y" }) == [[{"id":"y","x":1,"x\"":2}]])
local carry, calls, rollbacks = W.carry, 0, 0
function W.carry(...)
	local n, more = carry(...)
	if W.native then
		assert(n, "unexpected native refusal")
		calls = calls + 1
		if more then rollbacks = rollbacks + 1 end
	end
	return n, more
end

local function flight()
	local w = W.new { stakes = false }
	W.launchBaton(w, 0, 0, 0, 20, 7, 5, 0)
	return P.new(w, 1/50)
end
for _, budget in ipairs { 1, 2, 64 } do
	local ticks = 0
	local function clock() ticks = ticks + 1; return ticks end
	local n = P.advance(flight(), budget, clock)
	assert(n == budget and ticks == budget + 2, "counted clock read out of step")
	local S, pb = tw.web.slice, flight()
	local job = S.new("throw", function() return S.rest(pb) end)
	calls = 0
	assert(not S.resume(job, { steps = budget }))
	assert(calls == 1 and job.steps == budget, "counted slice re-entered C")
end

-- Keep every point at the first landing, even across counted slices. The
-- opt-out must leave ground effects and a replacement listener alone.
local function land(optOut, replace)
	local pb = flight()
	local w, ticks = pb.w, 0
	local first, points, later, effects = nil, {}, 0, {}
	local function contact(t, _, other, peak)
		if other then return end
		first = first or t
		if t == first then points[#points + 1] = peak else later = later + 1 end
		if optOut then w.skipLandingFor = contact end
	end
	w.onContact = contact
	w.onGround = function(t, _, peak) effects[#effects + 1] = t .. " " .. peak end
	local function clock() ticks = ticks + 1; return ticks end
	while not pb.done do
		P.advance(pb, 8, clock)
		if replace and first then w.onContact = function(...) contact(...) end end
	end
	assert(first and #effects > 0)
	return table.concat(points, " ") .. "/" .. table.concat(effects, "/"), later
end
local full, repeated = land(false, false)
local filtered, extra = land(true, false)
local replaced, resumed = land(true, true)
assert(full == filtered and filtered == replaced and repeated > 0 and resumed > 0)
assert(extra == 0, "repeated landing callbacks")

local function drop(w, id, x, z)
	local b = W.addPiece(w, { id = id, kind = "kubb", x = x, y = 4, z = z, stacked = true })
	W.wake(b)
	b.vz = -2
end
-- The first kubb hits the ground before another impact in the same step
-- overflows the contact table. Both paths must deliver the first hit once.
local function crowded(delayed)
	local w = W.new { stakes = false }
	if tight then
		for i = 1, 4 do drop(w, "k" .. i, i * 0.4, delayed and 0.4 or (i == 1 and 0.075 or 0.079)) end
	else
		for i = 1, 30 do
			W.addPiece(w, { id = "p" .. i, kind = "kubb", x = i % 7 * 0.004, y = 4 + i % 5 * 0.004,
				stacked = true, z = 0.075, yaw = i })
		end
		drop(w, "trigger", 0.01, delayed and 0.42 or 0.227)
		if not delayed then drop(w, "k1", 1.5, 0.075) end
	end
	return w
end
local function trace(native, advance, overflow)
	W.native = native
	local w = overflow and crowded() or tw.bench.world(false)
	local events, hits, pairs = {}, 0, 0
	local function log(kind, time, a, b, ...)
		assert(w.bodies[a.index] == a and (not b or w.bodies[b.index] == b))
		events[#events + 1] = table.concat({ kind, time, a.id, b and b.id or "-", a.vz, a.qx, b and b.vz or "-", ... }, " ")
	end
	w.onGround = function(time, a, ...)
		if a.id == "k1" then hits = hits + 1 end
		log("ground", time, a, nil, ...)
	end
	w.onContact = function(time, a, b, ...)
		if b then pairs = pairs + 1 end
		log("contact", time, a, b, ...)
	end
	calls, rollbacks = 0, 0
	if advance then
		local pb = P.new(w, 1/50)
		if overflow then
			local ticks = 0
			P.advance(pb, 1, function() ticks = ticks + 1; return ticks end)
		else P.finish(pb) end
	else W.run(w, overflow and W.tune.dt or nil) end
	if overflow then
		assert(w.steps == 1 and hits > 0 and (not native or rollbacks == 1), "missed the rollback")
	else assert(pairs > 0 and (not native or calls > 0), "missed the pair impacts") end
	return table.concat(events, "\n")
end
for _, advance in ipairs { false, true } do
	for _, overflow in ipairs { false, true } do
		local want = trace(false, advance, overflow)
		assert(trace(true, advance, overflow) == want, "impact sequence or body state differed")
	end
end

-- Run out of room after several frames, with too little budget to replay
-- them all. The next small slice must make progress without retrying C.
local function checkFrames(pb)
	for _, r in ipairs(pb.rec) do
		local count = r.start < 0 and 0 or pb.frames - r.start + 1
		assert(#r.data == 7 * count, "uncommitted poses after rollback")
	end
end
do
	local pb, ticks = P.new(crowded(true), 1/50), 0
	local function clock() ticks = ticks + 1; return ticks end
	calls, rollbacks = 0, 0
	P.advance(pb, tight and 32 or 24, clock)
	assert(rollbacks == 1 and pb.frames == 0, "missed the delayed rollback")
	checkFrames(pb)
	assert(P.advance(pb, 6, clock) == 6 and calls == 1, "retried the failed step")
	checkFrames(pb)
	if tight then
		P.finish(pb)
		checkFrames(pb)
		W.native = false
		local ref = P.new(crowded(true), 1/50)
		P.finish(ref)
		W.native = true
		assert(ref.frames == pb.frames and ref.steps == pb.steps)
		for i, r in ipairs(ref.rec) do
			local actual = pb.rec[i]
			assert(actual.start == r.start and #actual.data == #r.data)
			for j, v in ipairs(r.data) do assert(actual.data[j] == v) end
		end
	end
end

-- Two kings share their profile. A third has a different edge table. Both
-- must survive rebinding a different world on the same native context.
local function kings(native)
	W.native = native
	local w = W.new { stakes = false }
	for i = 1, 3 do
		local b = W.addPiece(w, { kind = "king", id = "king" .. i, x = i - 2, y = 4,
			z = 0.18, qw = 0, qx = 1, qy = 0, qz = 0 })
		if i == 3 then
			local c = {}
			for key, value in pairs(b.crown) do c[key] = value end
			c.edges = { table.unpack(c.edges) }
			b.crown = c
		end
		W.wake(b)
	end
	assert(w.bodies[1].crown.edges == w.bodies[2].crown.edges)
	W.run(w, 0.15)
	local out = {}
	for i, b in ipairs(w.bodies) do out[i] = string.pack("ddd", b.x, b.z, b.vz) end
	return table.concat(out)
end
local expected = kings(false)
assert(kings(true) == expected)
P.finish(flight())
assert(kings(true) == expected)

-- A thrown kubb driven deep into five that stand close: the overlap is recovered with the two pieces
-- in their own order, which the C once took for a recovery that had failed (4.3.0 to 4.3.4).
local function crowded(native)
	W.native = native
	local pieces = {}
	for i, p in ipairs {
		{ -2.4500000000000002, 7.9714238596388247, 0.0010098990616434714 },
		{ -2.3760000000000003, 7.9714238596388247, 0.0088376045920129896 },
		{ -2.302, 7.9714238596388247, 1.126105897652966e-05 },
		{ -2.4500000000000002, 7.8974238596388249, 0.0035825778560631804 },
		{ -2.3760000000000003, 7.8974238596388249, 0.0046156900257876563 },
	} do pieces[i] = { kind = "kubb", id = "k" .. i, x = p[1], y = p[2], yaw = p[3] } end
	local w = W.new { scene = "neon", surface = tw.scenes.get("neon").surface, side = "A", pieces = pieces }
	W.launchKubb(w, "thrown", -2.4500000000000002, 0, -0.00033781933553566967, 7, 15.051493545366123, 0)
	P.finish(P.new(w, 1/50))
	local out = {}
	for i = 1, w.n do
		local b = w.bodies[i]
		out[i] = string.pack("ddddd", b.x, b.y, b.z, b.qw, b.qx)
	end
	return table.concat(out)
end
assert(crowded(true) == crowded(false), "a crowded throw differs in C")
W.carry = carry
