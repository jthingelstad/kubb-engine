import "session/session"
import "session/check"
import "session/json"
local session, check = tw.web.session, tw.web.check
session.useTune("pointer")

test("a field lesson stands one kubb back up and throws on the same pitch", function()
	local s = session.new { mode = "practice", throw = "easy", lesson = "field" }
	local v = s:view()
	local t = v.dial.timing
	expect.eq(t.stop, 40)
	expect.eq(s.ts.playerX, 1)
	expect.eq(s.ts.markerX, 1)
	expect.eq(s.ts.markerY, 4.25)
	local out = s:frame { hand = { back = t.back, stop = t.stop } }
	expect.eq(s.recording.result.down, 1)
	expect.eq(out.event, "release")
	s:reset()
	expect.eq(#s.ts.items, 1)
	expect.eq(s.ts.items[1].toppled, false)
end)

test("hand checks the original angles before allowing any timing error", function()
	local s = session.new { mode = "practice", throw = "easy" }
	for _, h in ipairs { {}, false, {back = "99", stop = 7}, {back = 29, stop = 10},
		{back = 175, stop = 40}, {back = 90, stop = 0}, {back = 90, stop = 181},
		{back = 0/0, stop = 10}, {back = 100, stop = math.huge} } do
		local out = s:frame { hand = h }
		expect.eq(out.event, "letdown")
		expect.eq(out.action, nil)
		expect.eq(s.throws, 0)
	end
	local out = s:frame { hand = {back = 110, stop = 180} }
	expect.eq(out.event, "release")
	expect.eq(s.throws, 1)
end)

test("hand windows follow Standard, scale once and survive checkThrow and replay", function()
	for _, tl in ipairs { "easy", "standard", "hard" } do
		local s = session.new { mode = "match", seed = 1, first = "A", raising = "auto",
			start = {year=2026, month=12, day=23, hour=1, min=0},
			teams = { A = { name = "Ada", players = { {name = "Ada", key = "m1", throw = tl} } } } }
		local before = session.restore(s:snapshot())
		local t = s:view().dial.timing
		local g = tl == "easy" and 2 or (tl == "hard" and 1 or 1.5)
		expect.eq(t.sweep, tl == "easy" and 240 or 400)
		expect.eq(t.descent, tl == "easy" and 54 or 90)
		local p = s.ts.sol
		local ref = p.level.releaseHalf * 5 / p.level.meter.releaseHalf8
		expect.near(t.powerHi - t.back, g * p.level.powerHalf, 1e-6)
		expect.near(t.releaseHi - t.stop, g * ref, 1e-6)
		local a = s:frame { hand = { back = t.back + g, stop = t.releaseHi + 2 * g } }.action
		expect.near(s.recording.result.back, t.back + 1, 0.001)
		expect.near(s.recording.result.stop, t.stop + p.level.releaseHalf + 2, 0.001)
		expect.truthy(check.throw(before, a).ok)
		before:apply(a)
		expect.eq(before:hash(), s:hash())
	end
end)

test("throwing for a player who went away is on this client's own dial", function()
	local function match()
		return session.new { mode = "match", seed = 1, first = "A", raising = "auto",
			start = {year=2026, month=12, day=23, hour=1, min=0},
			teams = { A = { name = "Ada", players = { {name = "Ada", throw = "easy"} } } } }
	end
	local theirs, s = match(), match()
	s:setControl { sides = { "B" } }
	local aim = theirs:aimState()
	aim.phase, aim.back = "winding", -60
	s:showAim(aim)
	expect.eq(s:view().dial.phase, "winding", "the thrower's dial is shown")
	local h = s:hash()
	s:setControl { sides = { "B" } }
	expect.eq(s:view().dial.phase, "winding", "and still, while it is theirs")
	s:setControl { sides = { "A", "B" } }
	local t = s:view().dial.timing
	expect.truthy(t, "then its own, with the marks the hand needs")
	expect.eq(s:hash(), h)
	expect.eq(s:frame { hand = { back = t.back, stop = t.stop } }.event, "release")
end)
