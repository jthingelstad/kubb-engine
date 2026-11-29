-- Drawing a session's permanent grass geometry. No host rendering dependency.
import "session/api"
import "session/json"
local ground, session, json = tw.ground, tw.web.session, tw.web.json
session.useTune("pointer")

local function sample(rect, x, y)
	local u, v = (x - rect.x0) / rect.step, (y - rect.y0) / rect.step
	local i, j = math.min(rect.nx - 2, math.floor(u)), math.min(rect.ny - 2, math.floor(v))
	local a, b = u - i, v - j
	local k, h = j * rect.nx + i + 1, rect.h
	return (1 - b) * ((1 - a) * h[k] + a * h[k + 1]) + b * ((1 - a) * h[k + rect.nx] + a * h[k + rect.nx + 1])
end

test("native cells beside a worn node export its physical height on either coarse grid", function()
	local base = ground.get(77, "day", "grass")
	local G = assert(ground.owned(base))
	local pristine = json.encode(ground.describe(base, 0.5))
	expect.eq(json.encode(ground.describe(G, 0.5)), pristine)
	local A, B = G.views.A, G.views.B
	ground.press(A, 0.1, 0.1, 0.014)
	for _, step in ipairs { 0.25, 0.5 } do
		local p = ground.describe(G, step)
		expect.eq(#p.detail, 1)
		local d = p.detail[1]
		expect.eq(d.step, 0.1); expect.eq(d.nx, 3); expect.eq(d.ny, 3)
		local old = ground.describe(base, step)
		for i, h in ipairs(old.h) do expect.eq(p.h[i], h, "coarse grid alone misses this depression") end
		for _, t in ipairs { 0.01, 0.09, 0.1, 0.17, 0.19 } do
			for _, y in ipairs { 0.02, 0.1, 0.175 } do
				local h = sample(d, t, y)
				expect.near(h, 1000 * ground.at(A, t, y), 0.50000001)
				expect.near(h, 1000 * ground.at(B, -t, 8 - y), 0.50000001)
			end
		end
	end
	expect.eq(ground.describe(G, 0.1).detail, nil)
	expect.eq(G.wearRevision, 5)
	expect.eq(json.encode(ground.describe(base, 0.5)), pristine, "seeded field is private from wear")
end)

test("a coarse vertex hit does not spread the depression outside its physical support", function()
	local base = ground.get(77, "day", "grass")
	local G = assert(ground.owned(base))
	ground.press(G.views.A, 0, 0, 0.014)
	for _, step in ipairs { 0.25, 0.5 } do
		local p, pristine = ground.describe(G, step), ground.describe(base, step)
		expect.eq(json.encode(p.h), json.encode(pristine.h))
		expect.eq(json.encode(p.slopeX), json.encode(pristine.slopeX))
		expect.eq(json.encode(p.slopeY), json.encode(pristine.slopeY))
		expect.near(sample(p.detail[1], 0, 0), 1000 * ground.at(G.views.A, 0, 0), 0.50000001)
		expect.near(sample(p, 0.21, 0), sample(pristine, 0.21, 0), 1e-8)
	end
end)

test("export only the union of affected cells, including pitch boundaries and disjoint throws", function()
	local base = ground.get(77, "day", "grass")
	local G = assert(ground.owned(base))
	for _, xy in ipairs { { -3.5, -3.5 }, { 3.5, 11.5 }, { 0.04, 2.04 }, { 0.1, 2.1 }, { 0.2, 2.2 } } do
		ground.press(G.views.A, xy[1], xy[2], 0.025)
	end
	local p = ground.describe(G, 0.5)
	local counts, bounds = {}, ground.BOUNDS
	local stride = math.floor((bounds.x1 - bounds.x0) / ground.H_STEP + 0.5) + 1
	for _, d in ipairs(p.detail) do
		local ix = math.floor((d.x0 - bounds.x0) / d.step + 0.5)
		local iy = math.floor((d.y0 - bounds.y0) / d.step + 0.5)
		for j = 0, d.ny - 2 do
			for i = 0, d.nx - 2 do
				local k = (iy + j) * stride + ix + i + 1
				expect.eq(counts[k], nil, "no overlapping cell interiors")
				counts[k] = true
			end
		end
	end
	for j = 0, 149 do
		for i = 0, stride - 2 do
			local k = j * stride + i + 1
			expect.eq(counts[k], (G.wear[k] or G.wear[k + 1] or G.wear[k + stride] or G.wear[k + stride + 1]) and true)
		end
	end
	local reloaded = assert(ground.owned(base, ground.pack(G)))
	expect.eq(json.encode(ground.describe(reloaded, 0.5)), json.encode(p), "canonical geometry after restoring")
	expect.eq(reloaded.wearRevision, G.wearRevision)
end)

test("view revision follows only permanent changes of its installed grass", function()
	local s = session.new { mode = "practice", surface = "grass", scene = "day" }
	-- Exercise the view with an explicitly owned pitch, independently of session storage.
	local G = assert(ground.owned(s:groundOf()))
	s.ts.ground = G
	expect.eq(s:view().groundRevision, nil)
	ground.press(G.views.A, 0.1, 0.1, 0.014)
	expect.eq(s:view().groundRevision, 5)
	ground.press(G.views.B, -0.1, 7.9, 0.006)
	expect.eq(s:view().groundRevision, 5, "lighter repeat press")
	local fork = ground.fork(G)
	ground.press(fork.views.B, 0.8, 3.0, 0.014)
	expect.eq(s:view().groundRevision, 5, "private trial")
	ground.merge(G, fork)
	expect.eq(s:view().groundRevision, 10)
	ground.merge(G, fork)
	expect.eq(s:view().groundRevision, 10, "merging the same physical levels is idempotent")
end)

test("a sliced view retains the committed revision even after the first real press", function()
	import "tests/lua/session/helpers"
	local s = session.new { mode = "match", scene = "day", surface = "grass", seed = 77,
		start = { year = 2026, month = 11, day = 29, hour = 12, min = 0 } }
	local start, a = s:snapshot(), scriptedAction(s, tw.autothrow.rng(912), 1)
	local function call(method, arg)
		local r = json.decode(kubbCall(method, arg and json.encode(arg) or ""))
		assert(not r.error, r.error)
		return r
	end
	-- Supply one private pitch to this request. Observe ordinary contact writes
	-- to distinguish provisional reads before and after the first actual mark.
	local field = assert(ground.owned(s:groundOf()))
	local groundFor, press, changed = session.groundFor, ground.press, false
	session.groundFor = function() return field end
	ground.press = function(view, x, y, depth)
		press(view, x, y, depth)
		if view.G.wearRevision then changed = true end
	end
	local ok, err = pcall(function()
		expect.eq(call("restore", { snap = start }).groundRevision, nil)
		local f = call("apply", { a = a, slice = { steps = 5 } })
		local afterPress = false
		while f.inFlight do
			if changed then afterPress = true end
			expect.eq(call("view").groundRevision, nil)
			expect.eq(call("frameView").groundRevision, nil)
			f = call("advance", { steps = 9 })
		end
		expect.truthy(f.ok)
		expect.truthy(afterPress, "at least one slice after the physical surface changed")
		expect.truthy(call("view").groundRevision > 0)
	end)
	session.groundFor, ground.press = groundFor, press
	if not ok then error(err, 0) end
end)
