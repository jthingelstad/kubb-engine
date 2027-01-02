-- cpu.tune.pack (inkast.corner; core/cpu, built switched off): late in a big group the columns
-- may stand nearer the two lines, so the group stays in its corner.
import "core/tw"
import "core/cpu"
local cpu, autothrow = tw.cpu, tw.autothrow

local function k(id, x, y, now) return { id = id, kind = "kubb", role = "field", half = "B", x = x, y = y, angle = math.pi / 2, toppled = true, rethrown = now } end

-- toss n of `of`, with three kubbs lying in a column by the right corner
local function toss(n, of)
	return { kind = "toss", side = "A", lineY = 0, forwardY = 0, kubb = "a1", of = of, n = n, surface = "sand",
		pieces = { k("f1", 1.9, 4.67), k("f2", 1.9, 4.48), k("f3", 1.9, 4.29) } }
end

local function decide(s) return cpu.decide(s, autothrow.rng(7), "pro") end

local function on(fn)
	local t, old = cpu.tune.pack, cpu.tune.pack.pro
	t.pro = 1
	local ok, err = pcall(fn)
	t.pro = old
	if not ok then error(err, 0) end
end

test("pack: switched off at every level", function()
	for _, l in ipairs { "beginner", "club", "pro" } do expect.eq(cpu.tune.pack[l], 0, l) end
	expect.truthy(decide(toss(4, 7)).why.facts.spot ~= "pack", "none while it is off")
end)

test("pack: only late in a big group", function()
	on(function()
		expect.eq(decide(toss(4, 7)).why.facts.spot, "pack")
		expect.truthy(decide(toss(3, 7)).why.facts.spot ~= "pack", "the third of seven")
		expect.truthy(decide(toss(4, 6)).why.facts.spot ~= "pack", "the fourth of six")
	end)
end)

test("pack: nearer the centre line than before, and still over it", function()
	local before = decide(toss(4, 7)).intent
	on(function()
		local d = decide(toss(4, 7)).intent
		expect.truthy(d.ty < before.ty or math.abs(d.tx) > math.abs(before.tx), "nearer a line")
		expect.truthy(d.ty >= cpu.tune.pack.front and math.abs(d.tx) <= cpu.tune.pack.maxX, "not past it")
	end)
end)
