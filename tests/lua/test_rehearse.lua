-- Trying a throw in the head first (core/rehearse, field.sure): switched off it changes
-- nothing; switched on it is repeatable, leaves the throw's own draws alone and never
-- throws at a worse kubb than the rule and the tries allow.
import "core/tw"
import "core/cpu"
import "core/autothrow"
import "core/rehearse"

local cpu, autothrow, rehearse = tw.cpu, tw.autothrow, tw.rehearse

local function k(id, x, y, role, half)
	return { id = id, kind = "kubb", role = role or "field", half = half or "B", x = x, y = y, z = 0.075,
		qw = 1, qx = 0, qy = 0, qz = 0, toppled = false }
end

local function setup(pieces)
	local targets = {}
	for _, p in ipairs(pieces) do if p.role == "field" and p.half == "B" then targets[#targets + 1] = p.id end end
	return { kind = "baton", side = "A", lineY = 0, forwardY = 0, batonId = "baton1", pieces = pieces,
		targets = targets, surface = "grass" }
end

local function on(fn)
	local t = cpu.tune.rehearse
	local was = t.on
	t.on = 1
	local ok, err = pcall(fn)
	t.on = was
	if not ok then error(err, 0) end
end

-- one kubb near the line and far to the side, and a tight pair straight ahead
local function spread() return setup { k("a", -2, 5.2), k("b", 0.5, 5.6), k("c", 0.5, 5.8), k("d", 0.62, 5.7) } end

test("rehearse: switched off, and no throw rehearsed", function()
	expect.eq(cpu.tune.rehearse.on, 0)
	local was, n = rehearse.better, 0
	rehearse.better = function(_, _, _, d) n = n + 1; return d end
	for _, l in ipairs { "beginner", "club", "pro" } do cpu.decide(spread(), autothrow.rng(7), l) end
	rehearse.better = was
	expect.eq(n, 0)
end)

test("rehearse: the same throw every time, and the throw's stream left where it stood", function()
	on(function()
		local r1, r2 = autothrow.rng(11), autothrow.rng(11)
		local d1, d2 = cpu.decide(spread(), r1, "club"), cpu.decide(spread(), r2, "club")
		expect.eq(d1.intent.on, d2.intent.on)
		expect.eq(d1.intent.stance.x, d2.intent.stance.x)
		expect.eq(r1.next(), autothrow.rng(11).next())
	end)
end)

test("rehearse: another throw is named field.sure and says what it takes", function()
	on(function()
		local named = 0
		for seed = 1, 12 do
			local d = cpu.decide(spread(), autothrow.rng(seed), "club")
			if d.why.play == "field.sure" then
				named = named + 1
				expect.truthy(d.why.facts.takes > d.why.facts.took - 0.05)
				expect.truthy(not cpu.text(d.why):find("{", 1, true), cpu.text(d.why))
			end
		end
		print("rehearse: changed " .. named .. " of 12")
	end)
end)

test("rehearse: one field kubb, a base kubb, a king shot and a beginner are left alone", function()
	on(function()
		local was, n = tw.world.run, 0
		tw.world.run = function(w) n = n + 1; return was(w) end
		cpu.decide(setup { k("a", 0, 5.5) }, autothrow.rng(3), "pro")
		cpu.decide(spread(), autothrow.rng(3), "beginner")
		local s = spread()
		s.special = { boxes = {} }
		tw.world.run = was
		expect.eq(n, 0)
		local d = { kind = "baton", intent = {} }
		expect.eq(rehearse.better(s, autothrow.rng(3), "pro", d), d)
	end)
end)

test("rehearse: a host's pause is called between tries and changes nothing", function()
	on(function()
		local a = cpu.decide(spread(), autothrow.rng(5), "pro")
		local n = 0
		rehearse.pause = function() n = n + 1 end
		local b = cpu.decide(spread(), autothrow.rng(5), "pro")
		rehearse.pause = nil
		expect.truthy(n >= 24)
		expect.eq(a.intent.on, b.intent.on)
		expect.eq(a.intent.stance.x, b.intent.stance.x)
	end)
end)

-- field.double with it: a kubb laid in front of a base kubb is the last to be thrown at, since
-- the base kubb behind it counts only once no field kubb stands (II.B.4a)
test("rehearse: a double waits for the other kubbs when the level chases doubles", function()
	local function laid()
		return setup { k("a", 1.9, 7.5), k("d", -0.2, 7.7), k("e", -0.1, 7.62), k("b1", -0.2, 8, "base"), k("b2", 0.7, 8, "base") }
	end
	local function first(chase)
		local t, n = cpu.tune.double, 0
		local was = t.pro
		t.pro = chase
		local ok, err = pcall(on, function()
			for seed = 1, 12 do if cpu.decide(laid(), autothrow.rng(seed), "pro").intent.on ~= "a" then n = n + 1 end end
		end)
		t.pro = was
		if not ok then error(err, 0) end
		return n
	end
	local without, with = first(0), first(1)
	expect.truthy(without >= 9, "not chasing, the pair by the base kubb goes first: " .. without .. " of 12")
	expect.truthy(with <= 2, "chasing, it is left for last: " .. with .. " of 12")
end)
