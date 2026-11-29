-- Practice throws, whole: the plan's clean swing, the recording, the
-- playback camera, the drill.
import "session/session"
import "session/json"
tw.web.session.useTune("pointer") -- the web's tune: these tests were written for it
local session, json, throw = tw.web.session, tw.web.json, tw.web.throw

-- The plan's clean swing (throw.CLEAN on the plan's backswing and release),
-- thrown through the session's own action path.
local function cleanThrow(s)
	local ts = s.ts
	local r = {}
	for k, v in pairs(throw.CLEAN) do r[k] = v end
	r.back, r.releaseAngle = ts.sol.back, ts.sol.release
	-- the plan's clean throw: no nerves, unless the test asked for them
	if ts.nerves == nil then ts.nerves = false end
	local L, how = throw.playerLaunch(ts, r)
	local a = json.decode(json.encode(s:throwAction(L, how, { back = r.back, stop = r.releaseAngle, verdicts = L })))
	return s:apply(a), a
end
_G.cleanThrow = cleanThrow

test("a practice hit on a base kubb with the plan's clean swing", function()
	local s = session.new { mode = "practice" }
	local target = s.ts.markerOnId
	local out = cleanThrow(s)
	local rec = out.recording
	expect.eq(rec.result.legal, true)
	expect.truthy(rec.result.down >= 1, "a kubb down")
	expect.eq(rec.result.flag, rec.result.down .. " DOWN")
	local hit = false
	for _, id in ipairs(rec.result.toppled) do if id == target then hit = true end end
	expect.truthy(hit, "the target kubb is down")
	expect.eq(rec.timeline.firstHit.with, target)
	expect.truthy(rec.timeline.slow.from < rec.timeline.firstHit.t)
	expect.truthy(#rec.timeline.touches >= 1)
	expect.eq(rec.timeline.bursts[1].kind, "clean")
	expect.eq(rec.timeline.bursts[1].id, target)
	expect.eq(rec.result.verdicts.power, "ON")
	expect.eq(rec.result.verdicts.steady, "STEADY")
	-- the recording: every moved body from its first moving frame
	local baton
	for _, b in ipairs(rec.bodies) do if b.thrown then baton = b end end
	expect.truthy(baton, "the baton's track")
	expect.eq(baton.start, 0)
	local text = json.encode(rec)
	local back = json.decode(text)
	expect.eq(#back.bodies[1].poses, back.bodies[1].frames * 7)
	expect.near(rec.duration, rec.frames / 60, 1e-9)
	-- playback: the camera at a few times, the pieces where they are
	local p0 = s:showAt(0)
	local p1 = s:showAt(rec.timeline.firstHit.t + 0.5)
	local pe = s:showAt(rec.duration)
	expect.truthy(p0.camera.f > 0 and p1.camera.f > 0)
	expect.eq(pe.done, true)
	expect.near(p0.speed, 1, 1e-9)
	expect.near(s:showAt(rec.timeline.firstHit.t).speed, 0.3, 1e-9, "slow motion at the hit")
	expect.eq(p1.burst, "clean")
	-- the pitch after the throw: the target lies, the circle moved on to another kubb
	local v = s:view()
	local lying = false
	for _, it in ipairs(v.items) do if it.id == target and it.toppled then lying = true end end
	expect.truthy(lying)
	expect.truthy(s.ts.markerOnId ~= target, "the circle goes to a standing kubb")
	print(string.format("      recording %d frames, %d bodies, %d bytes", rec.frames, #rec.bodies, #text))
end)

test("a drill rests near its circle", function()
	local s = session.new { mode = "practice", drill = true }
	expect.eq(s.ts.projectile, "kubb")
	s:setTarget(0.8, 5.0)
	local out = cleanThrow(s)
	local rec = out.recording
	expect.eq(rec.projectile.how, "drill")
	expect.truthy(rec.result.restCm, "a rest distance")
	-- a clean drill runs on (playdate-kubb #121: mean 0.5 m from the circle on grass,
	-- the tail past 3 m); this one lands in the tail at 2.6 m
	expect.truthy(rec.result.restCm < 300, "within 3 m, got " .. tostring(rec.result.restCm))
	expect.eq(rec.result.flag, nil)
	expect.truthy(rec.result.restText:match(" AWAY$"))
	-- the drilled kubb is a piece of the pitch now, and the circle stays put
	local found = false
	for _, it in ipairs(s.ts.items) do if it.drilled then found = true end end
	expect.truthy(found)
	expect.near(s.ts.markerX, 0.8, 1e-9)
	print(string.format("      drill rest %d cm", rec.result.restCm))
end)

test("all base kubbs down stands the pitch up again", function()
	local s = session.new { mode = "practice" }
	for _, it in ipairs(s.ts.items) do
		if it.base and it.id ~= "b3" then it.toppled = true end
	end
	cleanThrow(s)
	local down = 0
	for _, it in ipairs(s.ts.items) do if it.base and it.toppled then down = down + 1 end end
	expect.eq(down, 0, "stood up after the last base kubb fell")
end)

test("no nerves on a person's meter (1.3.0): a clean swing goes on its line, the same every time, and says STRAIGHT", function()
	local function one(o)
		local s = session.new(o or { mode = "practice" })
		s.ts.nerves = true
		local out, a = cleanThrow(s)
		return out.recording, a
	end
	local rec, a = one()
	local v = rec.result.verdicts
	expect.eq(a.verdicts.sideV, 0, "the action carries sideV")
	expect.eq(v.sideV, a.verdicts.sideV)
	expect.eq(v.side, "STRAIGHT")
	-- the same swing gives the same throw
	local _, a2 = one()
	expect.eq(a2.launch.swivel, a.launch.swivel)
	expect.eq(a2.launch.speed, a.launch.speed)
	-- and the nerves, asked for, move nothing: the throw is the plan's own
	local s0 = session.new { mode = "practice" }
	local _, a0 = cleanThrow(s0)
	expect.eq(a0.launch.swivel, a.launch.swivel, "no draw moved the line")
	expect.eq(a0.launch.speed, a.launch.speed, "nor the length")
	expect.eq(a0.launch.tumble, a.launch.tumble, "nor the turn")
	-- on every player level
	for _, tl in ipairs(tw.plan.THROW_LEVELS) do
		local r1, b = one { mode = "practice", throw = tl }
		expect.eq(r1.result.verdicts.side, "STRAIGHT", tl)
		local _, b0 = cleanThrow(session.new { mode = "practice", throw = tl })
		expect.eq(b0.launch.swivel, b.launch.swivel, tl)
		expect.eq(b0.launch.speed, b.launch.speed, tl)
	end
end)

test("a throw recorded before the nerves replays with no sideways verdict", function()
	local s = session.new { mode = "practice" }
	local _, a = cleanThrow(s)
	a.verdicts.sideV = nil
	local s2 = session.new { mode = "practice" }
	local out = s2:apply(a)
	expect.eq(out.recording.result.verdicts.side, nil)
	expect.eq(out.recording.result.verdicts.power, "ON")
end)

test("wood strikes carry the solver time, kinds and bounded strength only once per pair", function()
	local s = session.new { mode = "practice" }
	s:setTarget(0, 4, true) -- a glancing strike lets the baton land beyond the king
	s:setStance(0.04, 0)
	local rec = cleanThrow(s).recording
	local seen, last = {}, 0
	expect.truthy(#rec.timeline.contacts > 0)
	for _, c in ipairs(rec.timeline.contacts) do
		local ids = { c.idA, c.idB }
		table.sort(ids)
		local pair = table.concat(ids, "/")
		expect.eq(seen[pair], nil)
		seen[pair] = true
		expect.truthy(c.t >= last and c.t <= rec.duration)
		expect.truthy(c.strength > 0 and c.strength <= 1)
		last = c.t
	end
	local first = rec.timeline.contacts[1]
	expect.eq(first.t, rec.timeline.firstHit.t)
	expect.truthy((first.a == "baton" and first.b == "king") or (first.b == "baton" and first.a == "king"))
	expect.truthy(rec.timeline.batonLanding.t > first.t, "the baton hit wood before it reached the ground")
end)

test("a miss records the thrown baton's first ground impulse on each surface", function()
	for _, surface in ipairs { "grass", "sand", "snow" } do
		local s = session.new { mode = "practice", surface = surface }
		s:setTarget(0.6, 5.0)
		local rec = cleanThrow(s).recording
		local land = rec.timeline.batonLanding
		expect.eq(land.surface, surface)
		expect.eq(land.t, rec.timeline.firstContact.t)
		expect.eq(rec.timeline.firstContact.with, "ground")
		expect.truthy(land.strength > 0 and land.strength <= 1)
	end
	local drill = session.new { mode = "practice", drill = true }
	local drilled = cleanThrow(drill).recording
	expect.eq(drilled.timeline.batonLanding, nil)
	expect.eq(drill:showAt(0).projectileIds[1], drilled.projectile.id)
end)

test("practice keeps the six working batons and picks one up for the next throw", function()
	local s = session.new { mode = "practice" }
	for i = 1, 7 do
		s:setTarget(0.7, 3.5)
		local rec = cleanThrow(s).recording
		local found, count = {}, 0
		for _, it in ipairs(rec.items) do
			if it.kind == "baton" then
				expect.eq(found[it.id], nil)
				found[it.id], count = true, count + 1
			end
		end
		expect.eq(count, math.min(i, 6))
		expect.truthy(found[rec.projectile.id])
		expect.eq(s:showAt(0).projectileIds[1], rec.projectile.id)
	end
	s:reset()
	for _, it in ipairs(s:view().items) do expect.truthy(it.kind ~= "baton") end
end)

test("a bounded practice checkpoint reproduces a drill and a reused baton on a played pitch", function()
	local s = session.new { mode = "practice", surface = "sand", level = "club" }
	for _ = 1, 6 do cleanThrow(s) end
	for _, drill in ipairs { true, true, false } do
		s:setDrill(drill)
		local original, action = cleanThrow(s)
		local checkpoint = s.practiceBefore
		expect.truthy(#checkpoint < 12000)
		local replay = session.restorePractice(checkpoint)
		local got = replay:apply(action)
		expect.eq(json.encode(got.recording), json.encode(original.recording))
		expect.eq(json.encode(replay.ts.items), json.encode(s.ts.items))
	end
end)
