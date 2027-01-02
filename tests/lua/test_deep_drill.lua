-- A drill is less sure the deeper it goes (autothrow.tune.deepDrill), in Kubb's own hand only.
import "core/tw"
import "core/cpu"
import "core/throwplan"

local autothrow, plan = tw.autothrow, tw.plan

-- how far the POWER press is off, over many throws at a spot `depth` m out
local function spread(depth, times, pressHand)
	local t = autothrow.tune
	local was = { t.deepDrill.times, t.pressHand, t.sharedHand }
	t.deepDrill.times, t.pressHand, t.sharedHand = times, 1, 1
	local s = { kind = "toss", side = "A", lineY = 0, forwardY = 0, kubb = "a1", pieces = {}, n = 1, of = 1,
		surface = "grass", pressHand = pressHand }
	local ok, sum = pcall(function()
		local sum = 0
		for i = 1, 60 do
			local a = autothrow.choose(s, autothrow.rng(100 + i), 1, "pro", { kind = "toss", why = {},
				intent = { tx = 1, ty = depth, basket = 1, spin = 0, arc = plan.arcFor("drill"), standY = 0 } })
			local d = a.swing.back - a.plan.back
			sum = sum + d * d
		end
		return math.sqrt(sum / 60)
	end)
	t.deepDrill.times, t.pressHand, t.sharedHand = was[1], was[2], was[3]
	if not ok then error(sum, 0) end
	return sum
end

test("deep drill: the same hand at the basket, three times the error by the baseline", function()
	expect.near(spread(4.5, 3), spread(4.5, 1), 1e-12, "at the basket")
	local r = spread(7.86, 3) / spread(7.86, 1)
	expect.truthy(r > 2.5 and r < 3.5, "by the baseline: " .. r)
	local mid = spread(6.43, 3) / spread(6.43, 1)
	expect.truthy(mid > 1.6 and mid < 2.4, "half way: " .. mid)
end)

test("deep drill: a mode's own hand is left alone", function()
	expect.near(spread(7.86, 3, "standard"), spread(7.86, 1, "standard"), 1e-12)
end)
