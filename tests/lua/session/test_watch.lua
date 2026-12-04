-- Watching the other side throw (1.13.2; session/watch.lua, setView's `watch`): the
-- other side's recordings come with the chosen watch camera in place of the end camera,
-- a function of the shown time alone, the projectile kept in view through its flight;
-- the director cuts at most once; nothing the match does changes.
import "session/api"
import "session/watch"
import "session/json"
import "core/camera"
tw.web.session.useTune("pointer")
local api, json, camera, watch = tw.web.api, tw.web.json, tw.camera, tw.web.watch

local function call(method, a)
	local r = json.decode(api.call(method, a and json.encode(a) or nil))
	assert(not r.error, r.error)
	return r
end

local START = { year = 2026, month = 11, day = 26, hour = 12, min = 0 }
local BOX = { left = 6, top = 22, right = 394, bottom = 236 }

-- Plays seed 7 with the view from A (watch: the camera, or nil), and calls each(o, s0) for
-- each of B's throws with its recording's showAt at 0. Returns the actions and snapshot.
local function play(w, each)
	call("new", { mode = "match", cpu = "both", seed = 7, maxTurns = 8, start = START })
	call("setView", { side = "A", watch = w })
	local acts, nB = {}, 0
	for _ = 1, 40 do
		local v = call("view")
		local n = v.need
		if n.kind ~= "throw" then break end
		local o
		for _ = 1, 900 do
			o = call("frame", { dt = 1 / 30 })
			if o.action then break end
		end
		acts[#acts + 1] = json.encode(o.action)
		if n.side == "B" then
			nB = nB + 1
			if each then each(o, call("showAt", { t = 0 })) end
		end
		if nB >= 4 then break end
	end
	expect.truthy(nB >= 1, "B threw")
	local snap = json.encode(call("snapshot"))
	call("setView", {})
	return table.concat(acts, "\n"), snap
end

test("setView's watch: kept when it is one of the four, dropped otherwise", function()
	expect.eq(call("setView", { side = "A", watch = "tv" }).watch, "tv")
	expect.eq(call("setView", { side = "A", watch = "side" }).watch, "side")
	expect.eq(call("setView", { side = "A", watch = "drone" }).watch, nil)
	expect.eq(call("setView", { side = "A" }).watch, nil)
	call("setView", {})
end)

for _, w in ipairs { "near", "side", "target", "tv" } do
	test("watch = " .. w .. ": B's throws through the watch camera, a function of the time, the baton in view", function()
		local seen = 0
		play(w, function(o, s0)
			local rec = o.recording
			if rec.kind == "togo" then return end
			expect.eq(s0.camera.kind, "watch", "the watch camera")
			local pid = rec.projectile and rec.projectile.id
			local dur = rec.duration
			local shots = {}
			local inView, flying = 0, 0
			for i = 0, 24 do
				local t = dur * i / 24
				local s = call("showAt", { t = t })
				local c = s.camera
				expect.eq(c.kind, "watch")
				expect.truthy(c.pz > 0.3, "above the grass")
				expect.near(c.rz, 0, 1e-12, "the horizon level")
				shots[#shots + 1] = c.shot
				-- the same picture asked again
				local again = call("showAt", { t = t }).camera
				expect.eq(json.encode(again), json.encode(c), "a function of the shown time")
				-- before it lands, the projectile (over the pitch) is in the box
				local hit = rec.timeline and rec.timeline.firstHit
				if hit and t < hit.t - 0.05 and t > 0.1 then
					for _, it in ipairs(s.items) do
						if it.id == pid and math.abs(it.x) < 3 and it.y > -0.5 and it.y < 8.5 then
							flying = flying + 1
							local sx, sy = camera.project(c, it.x, it.y, it.z)
							if sx and sx > BOX.left - 40 and sx < BOX.right + 40 and sy > BOX.top - 40 and sy < BOX.bottom + 40 then
								inView = inView + 1
							end
						end
					end
				end
			end
			if flying > 0 then expect.truthy(inView >= flying * 0.75, ("%d of %d flying frames in view"):format(inView, flying)) end
			-- the angle changes at most once (the director's one cut), never back
			local changes = 0
			for i = 2, #shots do if shots[i] ~= shots[i - 1] then changes = changes + 1 end end
			expect.truthy(changes <= (w == "tv" and 1 or 0), w .. ": " .. table.concat(shots, " "))
			seen = seen + 1
		end)
		expect.truthy(seen >= 1, "a recording watched")
	end)
end

test("the watch camera changes nothing the match does", function()
	local a0, s0 = play(nil)
	local a1, s1 = play("tv")
	expect.eq(a1, a0, "the same throws")
	expect.eq(s1, s0, "the same snapshot")
end)

test("with no watch, the end camera as before", function()
	play(nil, function(o, s0)
		if o.recording.kind ~= "togo" then expect.eq(s0.camera.kind, "end") end
	end)
end)

test("the director: one of the three angles, the same for the same launch", function()
	local tr = watch.track(function(t)
		local k = math.min(1, t / 0.5)
		return k, 7.7 - 4.2 * k, 1 + 2 * k * (1 - k)
	end, 1)
	local rec = { duration = 1, projectile = { kind = "baton" }, launch = { speed = 9, loft = 8 },
		timeline = { firstHit = { t = 0.5, x = 1, y = 3.5, z = 0.1 } } }
	local seenShots = {}
	for i = 0, 59 do
		rec.launch.speed = 8 + i * 0.0371
		local before = watch.camera(nil, "tv", rec, tr, 0.1, BOX).shot
		local after = watch.camera(nil, "tv", rec, tr, 0.9, BOX).shot
		expect.eq(watch.camera(nil, "tv", rec, tr, 0.1, BOX).shot, before, "the same pick")
		seenShots[before] = true
		seenShots[after] = true
		expect.truthy(before == "near" or before == "side" or before == "target", before)
	end
	local n = 0
	for _ in pairs(seenShots) do n = n + 1 end
	expect.eq(n, 3, "every angle is used")
end)
