-- A low automatic field shot from the line. Two mirrored layouts taken
-- down to just the wood needed for the obstruction.
import "session/session"
tw.web.session.useTune("pointer")
local T = tw.web.throw

local function board(x, y, line, own, side, extra, role)
	local other = side == "A" and "B" or "A"
	local pieces = {
		{ id = "own", kind = "kubb", half = side, role = "field", x = own, y = line },
		{ id = "far", kind = "kubb", half = other, role = role or "field", x = x, y = y },
		{ id = "king", kind = "king", x = 0, y = 4 },
		extra,
	}
	local s = T.new { surface = "grass" }
	s.kingGuard = true
	T.prepare(s, { side = side, lineY = 0, forwardY = line, advY = line, projectile = "baton",
		batonId = "baton1", targets = { "far" }, pieces = pieces })
	T.setTarget(s, x, y, true)
	return s
end

local function first(s)
	local l, how = T.playerLaunch(s, { back = s.sol.back, releaseAngle = s.sol.release,
		flickFrac = 1, smoothness = 1, shake = 0, pull = 1, how = "stopped" })
	local rec, res = T.fire(s, l, how)
	expect.eq(res.completion, "rest")
	expect.truthy(not res.kingToppled)
	return rec.timeline.contacts[1].t, res.firstHit.with
end

test("avoid releasing inside our own line kubb, including off-centre aim", function()
	for _, sign in ipairs { -1, 1 } do
		local x, side = sign * 1.25, sign == 1 and "A" or "B"
		-- At 1.1 m the level hand already clears the wood. At 55 cm
		-- its lowered tail needs a sideways step.
		expect.eq(board(x,4.10,3,x,side).playerX, x)
		for _, cm in ipairs { 0, 3, 6, 10 } do
			local s = board(x, 4.10, 3.55, x + sign * cm / 100, side)
			expect.near(s.playerX, cm <= 3 and x - sign * 0.5 or x, 1e-8)
			expect.eq(s.playerY, 3.55)
			expect.eq(s.markerX, x)
			expect.truthy(not s.stanceSet)
			local t, hit = first(s)
			expect.truthy(t > 0)
			expect.eq(hit, "far")
		end
		local s = board(x, 4.1, 3.55, x, side)
		T.setTarget(s, x + 0.01, 4.10, false)
		expect.near(s.playerX, x + 0.01 - sign * 0.5, 1e-8)
		expect.eq(s.markerX, x + 0.01)
		T.setStance(s, x, 3.55)
		T.setTarget(s, x, 4.10, true)
		expect.eq(s.playerX, x)
		local t, hit = first(s)
		expect.eq(t, 0)
		expect.eq(hit, "own")
	end
end)

test("the centre stake on either side and the clear lane beside it", function()
	for _, sign in ipairs { -1, 1 } do
		local x = 2.468 * sign
		local s = board(x, 4.167, 3.599, 1, "A")
		expect.near(s.playerX, x - sign * 0.5, 1e-8)
		expect.eq(s.markerX, x)
		local _, hit = first(s)
		expect.eq(hit, "far")
		expect.eq(board(2.43 * sign, 4.167, 3.599, 1, "A").playerX, 2.43 * sign)
		expect.eq(board(x, 4.167, 0, 1, "A").playerX, x)
		expect.eq(board(x, 8, 0, 1, "A", nil, "base").playerX, x)
	end
end)

test("decline a step that brings the king in line; leave the computer alone", function()
	local s = board(0.36, 4.7, 3.6, 0.36, "A")
	expect.eq(s.playerX, 0.36)
	s = board(1.25, 4.1, 3, 1.25, "A")
	s.kingGuard = nil
	T.freeStance(s)
	expect.eq(s.playerX, 1.25)
end)

test("a blocked alternative sends the stance the other way; a clear step keeps touch arc and tilt", function()
	local extra = { id = "other", kind = "kubb", half = "A", role = "field", x = 0.77, y = 3.55 }
	local s = board(1.25, 4.1, 3.55, 1.25, "A", extra)
	expect.eq(s.playerX, 1.75)
	s = board(1.25, 4.1, 3.55, 1.25, "A")
	T.setArc(s, 60)
	T.stepSide(s, 1)
	local tilt = s.tilt
	T.setTarget(s, 1.26, 4.1, false)
	expect.near(s.playerX, 0.76, 1e-8)
	expect.eq(T.effectiveRelease(s), 60)
	expect.truthy(tilt and tilt ~= 0)
	expect.eq(s.tilt, tilt)
end)
