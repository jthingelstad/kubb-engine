-- The king out of the line (2026-12-02; docs/SESSION.md "The king out of the line"): the
-- aim the engine offers a person keeps the king out of the line to a field kubb, and a
-- person's kubbs thrown in start to one side of the middle. The positions are made by hand
-- (a world result made up here, as test_qafixes does), so each case is exactly the one named.
import "session/session"
import "session/check"
import "core/match"
tw.web.session.useTune("pointer")
local session, cmatch, throw, check = tw.web.session, tw.match, tw.web.throw, tw.web.check

local START = { year = 2026, month = 12, day = 2, hour = 10, min = 0 }

local function new(o)
	local m = { mode = "match", seed = 3, start = START, raising = "auto", first = "A",
		teams = { A = { players = { "Mighty Maple" } }, B = { players = { "Quiet Juniper" } } } }
	for k, v in pairs(o or {}) do m[k] = v end
	return session.new(m)
end

-- A made-up throw: these pieces toppled; `rest` the thrown kubb's resting place (view
-- frame), lying. The session then sets up the next throw as it always does.
local function throwIt(s, toppled, rest)
	local king = false
	for _, id in ipairs(toppled) do if id == "king" then king = true end end
	local res = { toppled = toppled, kingToppled = king, touched = {}, bodies = {} }
	if rest then
		local h = math.sqrt(0.5)
		res.bodies[s.setup.kubb] = { x = rest[1], y = rest[2], z = 0.04, qw = h, qx = h, qy = 0, qz = 0 }
	end
	cmatch.resolve(s.m, res, false)
	s:advance()
end

-- Team A fells `toppled` with its first baton and misses with the rest; Team B throws them
-- in to `rests` (B's view frame); A's kubbs are raised by the engine. Returns the session
-- at Team B's first baton.
local function toField(rests, o)
	local s = new(o)
	local fell = {}
	for i = 1, #rests do fell[i] = "b" .. i end
	throwIt(s, fell)
	for _ = 1, 20 do
		if s.setup.kind == "toss" then break end
		throwIt(s, {})
	end
	for _, r in ipairs(rests) do throwIt(s, {}, r) end
	expect.eq(s.setup.kind, "baton", "Team B's batons")
	expect.eq(s.setup.side, "B")
	return s
end

-- How near the offered line passes the king's centre, view frame.
local function lineGap(s)
	local ts = s.ts
	local king
	for _, it in ipairs(ts.items) do if it.kind == "king" and not it.toppled then king = it end end
	local px, py, tx, ty = ts.playerX, ts.playerY, ts.markerX, ts.markerY
	local dx, dy = tx - px, ty - py
	local f = ((king.x - px) * dx + (king.y - py) * dy) / (dx * dx + dy * dy)
	f = math.max(0, math.min(1, f))
	return math.sqrt((px + f * dx - king.x) ^ 2 + (py + f * dy - king.y) ^ 2)
end

test("the king's reach: its half width, a baton's half length and the margin", function()
	local k = tw.body.kinds
	expect.near(throw.kingReach(), k.king.hx + k.baton.length / 2 + throw.tune.kingMargin, 1e-12)
	expect.near(throw.kingReach(), 0.245, 1e-9)
end)

test("a field kubb straight behind the king: the stance moves along the line, the target stays", function()
	local s = toField { { 0, 5.5 } }
	local a = s:aimView()
	expect.eq(a.marker.kind, "field")
	expect.near(a.marker.x, 0, 0.05, "the circle on the kubb")
	expect.eq(a.thrower.set, false, "a stance not set: the engine's offer")
	expect.truthy(math.abs(a.thrower.x) > 0.5, "the stance moved along the line: " .. a.thrower.x)
	expect.truthy(lineGap(s) >= throw.kingReach() - 1e-9, "the line clears the king's reach: " .. lineGap(s))
	expect.eq(a.kingInLine, nil)
	expect.eq(s:need().setup.kingInLine, nil)
	-- the live check takes the stance the engine offered (a stance not set)
	local act = s:throwAction({ speed = 7, loft = 30, swivel = 0, tilt = 0, tumble = 0, legal = true },
		"baton", { back = 90, stop = 60 })
	expect.eq(act.stance.set, false)
	expect.near(act.stance.x, a.thrower.x, 1e-12)
end)

test("a field kubb already clear of the king: straight behind it, as before", function()
	local s = toField { { 1.2, 5.5 } }
	local a = s:aimView()
	expect.near(a.thrower.x, a.marker.x, 1e-9, "plan.stance's")
	expect.eq(a.kingInLine, nil)
end)

test("the nearest field kubb that can be cleared before a nearer one that cannot", function()
	-- (0.02, 4.25): just past the king, no spot on the line clears it; (0.9, 6.2) can
	local s = toField { { 0.02, 4.25 }, { 0.9, 6.2 } }
	local a = s:aimView()
	-- (raised where they lie: within a few cm of where they came to rest)
	expect.truthy(math.abs(a.marker.x - 0.9) < 0.2 and math.abs(a.marker.y - 6.2) < 0.2,
		string.format("the clear one: %.2f, %.2f", a.marker.x, a.marker.y))
	expect.eq(s:need().setup.kingInLine, nil)
end)

test("no line can clear the king: today's nearest target, and the warning", function()
	local s = toField { { 0.02, 4.25 } }
	local a = s:aimView()
	expect.truthy(math.abs(a.marker.y - 4.25) < 0.2, "the only target")
	expect.eq(s:need().setup.kingInLine, true, "need.setup.kingInLine")
	expect.eq(a.kingInLine, true, "aim.kingInLine")
end)

test("a stance set by hand is never moved; the aim says when its line meets the king", function()
	local s = toField { { -1.2, 5.5 } }
	local a = s:aimView()
	expect.eq(a.kingInLine, nil)
	-- from the far end of the line (held to 2.5), the line to the kubb on the left passes
	-- about 0.17 m from the king's centre
	s:setStance(3.0, 0)
	a = s:aimView()
	expect.eq(a.thrower.set, true)
	expect.near(a.thrower.x, 2.5, 1e-9, "where it was put")
	expect.truthy(lineGap(s) < throw.kingReach(), "through the king's reach: " .. lineGap(s))
	expect.eq(a.kingInLine, true)
	expect.eq(s:need().setup.kingInLine, nil, "the aim offered was clear")
	s:setTarget(0.3, 6.5, false) -- an empty spot: no field kubb, no warning
	expect.eq(s:aimView().kingInLine, nil)
end)

test("the computer's throw is offered nothing new", function()
	local s = toField({ { 0, 5.5 } }, { cpu = "B" })
	expect.eq(s.ts.kingGuard, nil)
	expect.eq(s:need().setup.kingInLine, nil)
	expect.eq(s:aimView().kingInLine, nil)
end)

test("a person's kubbs thrown in start to one side, and stay there for the turn", function()
	local s = new {}
	throwIt(s, { "b1", "b2" })
	for _ = 1, 20 do
		if s.setup.kind == "toss" then break end
		throwIt(s, {})
	end
	local off = throw.kingReach() + throw.tune.inkastSpread
	local a = s:aimView()
	expect.near(math.abs(a.marker.x), off, 1e-9, "to one side")
	expect.near(a.marker.x, off, 1e-9, "the right, with nothing to group with")
	-- (3.3.0) the circle offered is the landing that rests at home (5.5 m, markerHome)
	expect.truthy(a.marker.y > 3 and a.marker.y < 5.5, "the landing short of home: " .. a.marker.y)
	-- the second kubb starts from the circle the first was thrown at
	s:setTarget(0.8, 5.8, false)
	throwIt(s, {}, { 0.8, 5.8 })
	expect.eq(s.setup.kind, "toss")
	expect.near(s:aimView().marker.x, 0.8, 1e-9)
	-- switched off, the middle as before
	throw.tune.kingAware = false
	local t = new {}
	throwIt(t, { "b1" })
	for _ = 1, 20 do
		if t.setup.kind == "toss" then break end
		throwIt(t, {})
	end
	throw.tune.kingAware = true
	expect.near(t:aimView().marker.x, 0, 1e-12)
end)

test("kubbs thrown in group with field kubbs already standing on the left", function()
	-- turn 1: B's kubb rests on B's left in A's half and is raised; B's batons all miss ...
	local s = toField { { -1.0, 5.0 } }
	for _ = 1, 20 do
		if s.setup.side == "A" then break end
		throwIt(s, {})
	end
	-- ... A fells b2 and misses with the rest; B throws it in, beside the one still standing
	throwIt(s, { "b2" })
	for _ = 1, 20 do
		if s.setup.kind == "toss" then break end
		throwIt(s, {})
	end
	expect.eq(s.setup.kind, "toss")
	expect.eq(s.setup.side, "B")
	local standing = 0
	for _, it in ipairs(s.ts.items) do
		if it.role == "field" and not it.toppled and it.half ~= s.ts.side then standing = standing + 1 end
	end
	expect.eq(standing, 1, "the field kubb left standing")
	local x = s:aimView().marker.x
	expect.near(x, -(throw.kingReach() + throw.tune.inkastSpread), 1e-9, "the left, with it")
end)

test("an advantage-line step and precise target survive validation and replay", function()
	-- B fells one field kubb and leaves the other for A to stand by.
	local s = toField { { -1.25, 4.45 }, { -1, 4.7 } }
	throwIt(s, { "b2" })
	for _ = 1, 12 do
		if s.setup.kind == "toss" then break end
		throwIt(s, {})
	end
	expect.eq(s.setup.kind, "toss")
	throwIt(s, {}, { 1.25, 4.12 })
	s:setTarget(1.26, 4.1, false)
	local before = s:snapshot()
	local action
	for i = 1, 70 do
		local arm = i <= 15 and -i * 6 or math.min(60, -90 + (i - 15) * 15)
		local f = s:frame { dt = 1 / 60, arm = arm }
		if f.action then action = f.action; break end
	end
	expect.truthy(action)
	expect.eq(action.stance.set, false)
	expect.near(action.stance.x, 0.76, 1e-8)
	expect.near(action.target.x, 1.26, 1e-8)
	local remote = session.restore(before)
	local result = check.throw(remote, action)
	expect.truthy(result.ok, result.why)
	remote:apply(action)
	expect.eq(remote:hash(), s:hash())
end)

test("an earlier hit leaves a fallen kubb in the lane", function()
	-- The upright b1 is beyond the fallen b2, clear of the approach.
	local s = toField { { -1.25, 4.89 }, { -1, 4.7 } }
	local h = math.sqrt(0.5)
	cmatch.resolve(s.m, { toppled = { "b2" }, touched = {}, kingToppled = false, bodies = {
		b2 = { x = -1.25, y = 4.7, z = 0.035, qw = h, qx = h, qy = 0, qz = 0, toppled = true },
	} }, false)
	s:advance()
	local ts = s.ts
	s:setTarget(-1.25, 5, true)
	expect.eq(s:aimView().marker.blocker, nil)
	local L, how = throw.playerLaunch(ts, { back = ts.sol.back - 10, releaseAngle = ts.sol.release,
		flickFrac = 1, smoothness = 1, shake = 0, pull = 1, how = "stopped" })
	local rec = s:applyThrow(s:throwAction(L, how, {}))
	s:setTarget(-1.25, 5, true)
	local b = s:aimView().marker.blocker
	expect.eq(rec.result.hit, "b2")
	expect.eq(rec.result.down, 0)
	expect.eq(b.id, "b2")
	expect.near(b.y, s.setup.debris[1].y, 1e-8)
	-- It moved after contact. The warning follows the new pose, not the old one.
	expect.truthy(b.y > 4.701, "fallen piece y "..b.y)
	throw.setStance(ts, 2.4, 0)
	expect.eq(s:aimView().marker.blocker, nil)
	throw.setStance(ts, -1.25, 0)
	expect.truthy(s:aimView().marker.blocker)
	s:setTarget(-0.85, 5, false)
	expect.eq(s:aimView().marker.blocker, nil)
	s:setTarget(-1.25, 5, true)
	-- At this range even a high arc ends close to the fallen kubb.
	-- A longer throw that clears its full height removes the warning.
	throw.setArc(ts, 60)
	expect.truthy(s:aimView().marker.blocker)
	s:setTarget(-1.25, 5.55, false)
	expect.eq(s:aimView().marker.blocker, nil)
	throw.prepare(ts, s.setup)
	expect.eq(ts.lastBlocker, nil)
end)
