-- A six-kubb group a metre across the line. Go through the player's
-- ordinary aim and release, including where the session starts the baton.
import "session/session"
tw.web.session.useTune("pointer")
local throw = tw.web.throw

local function group(step)
	local pieces = {
		{ id = "king", kind = "king", x = 0, y = 4, yaw = 0 },
		{ id = "line", kind = "kubb", role = "field", x = -1.3, y = 3.15, yaw = 0 },
	}
	local targets = {}
	for row = 0, 2 do
		for i = 0, row do
			local id = "k" .. (#targets + 1)
			targets[#targets + 1] = id
			pieces[#pieces + 1] = { id = id, kind = "kubb", role = "field", yaw = 0,
				x = 1.3 + (i - row / 2) * step, y = 4.15 + row * step }
		end
	end
	local s = throw.new { surface = "grass" }
	throw.prepare(s, { side = "A", lineY = 0, forwardY = 3.15, advY = 3.15, projectile = "baton",
		pieces = pieces, targets = targets, batonId = "baton" })
	throw.setTarget(s, 1.3, 4.15, true)
	return s
end

test("the ordinary swing drives through a group at one metre, including small timing errors", function()
	local total = 0
	for _, step in ipairs { 0.08, 0.09, 0.12 } do
		for _, off in ipairs { -4, 0, 6 } do
			local s = group(step)
			local p = s.sol
			expect.eq(s.arcSet, false)
			expect.near(p.dist, 1)
			expect.truthy(p.release + off >= 1, "a reachable tap")
			local L, how = throw.playerLaunch(s, { back = p.back, releaseAngle = p.release + off })
			expect.near(L.speed, 7, 0.01)
			expect.truthy(L.loft < 0)
			local _, r, legal = throw.fire(s, L, how)
			expect.truthy(legal)
			expect.eq(r.completion, "rest")
			expect.eq(r.firstHit.with, "k1")
			for _, id in ipairs(r.toppled) do
				expect.truthy(id:match("^k%d$"))
				total = total + 1
			end
		end
	end
	expect.truthy(total >= 27, "at least three per throw on average, got " .. total .. " in nine throws")
end)

test("a deeper pull adds pace on the default line and a raised arc still offers touch", function()
	local s = group(0.09)
	local function swing(back)
		return throw.playerLaunch(s, { back = back or s.sol.back, releaseAngle = s.sol.release })
	end
	local plain, hard = swing(), swing(s.sol.powerHi + 20)
	expect.truthy(hard.speed > plain.speed + 1)
	expect.near(hard.loft, plain.loft)
	throw.setArc(s, 4)
	expect.truthy(swing().speed > plain.speed + 1)
	throw.setArc(s, 30)
	local touch = swing()
	expect.truthy(touch.speed < plain.speed - 1 and touch.loft > 0)
	expect.truthy(swing(s.sol.powerHi + 20).loft > touch.loft)
end)
