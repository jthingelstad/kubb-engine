-- field.king (core/cpu kingWide, read.kingMargin; built switched off): a baton at a field
-- or base kubb on a line that passes too near the king is moved along the throwing line,
-- or to another kubb, at a level that knows the play. Built switched off in 1.4.3 and
-- switched on at every level in 1.5.0; these tests switch it off and on to compare.
import "core/tw"
import "core/world"
import "core/cpu"
import "core/throwplan"

local cpu, autothrow, read, world = tw.cpu, tw.autothrow, tw.read, tw.world
local LEVELS = { "kid", "beginner", "club", "pro" }

local function k(id, half, x, y, role)
	return { id = id, kind = "kubb", role = role or "field", half = half, x = x, y = y, toppled = false }
end
local function kingAt(x, y) return { id = "king", kind = "king", role = "king", x = x, y = y, toppled = false } end

local function baton(pieces, targets, kingShot)
	return { kind = "baton", side = "A", lineY = 0, forwardY = 0, batonId = "baton1",
		pieces = pieces, targets = targets, surface = "grass", kingShot = kingShot }
end

-- Run fn with field.king on at every level (or off), then put the switches back.
local function withKing(on, fn)
	local p, saved = cpu.tune.king, {}
	for _, l in ipairs(LEVELS) do saved[l] = p[l]; p[l] = on and 1 or 0 end
	local ok, err = pcall(fn)
	for _, l in ipairs(LEVELS) do p[l] = saved[l] end
	if not ok then error(err, 0) end
end

test("field.king: on at every level as shipped (1.5.0)", function()
	for _, l in ipairs({ "kid", "beginner", "club", "pro" }) do
		expect.eq(cpu.knows("king", l), true, l)
	end
	expect.eq(tw.plays["field.king"].phase, "field")
end)

-- The reviewer's probe: the king at (0, 4) and one field kubb straight behind it, `gap` m
-- further on, thrown at from the baseline by `level` with seed 1..n; how many throws
-- toppled the king.
local function probe(gap, level, n, x)
	local toppled = 0
	for seed = 1, n do
		local fy = 4 + gap
		local s = baton({ k("f1", "B", x or 0, fy), kingAt(0, 4) }, { "f1" })
		local a = autothrow.choose(s, autothrow.rng(seed), 1, level)
		local w = world.new { surface = "grass", stakes = false,
			pieces = { { id = "f1", kind = "kubb", x = x or 0, y = fy }, { id = "king", kind = "king", x = 0, y = 4 } } }
		autothrow.launch(w, s, a)
		world.run(w, 4)
		if w.byId.king.toppled then toppled = toppled + 1 end
	end
	return toppled
end

-- Measured with these seeds (60 throws each; off, then on; KING_PROBE=1 prints them):
--   gap 0.3 m: beginner 32 / 9, club 52 / 7, pro 60 / 6 (no safe stance: the widest)
--   gap 0.6 m: beginner 25 / 1, club 32 / 2, pro 43 / 0
--   gap 1.0 m: beginner 15 / 2, club 16 / 2, pro 9 / 0
-- The test holds each on count to at most half the off count and to 15 in 60 (gap
-- 0.3 m) or 6 in 60 (the others).
test("field.king: the probe's kubb behind the king topples it far less often", function()
	local N = 60
	for _, gap in ipairs({ 0.3, 0.6, 1.0 }) do
		for _, l in ipairs(LEVELS) do
			local off, on
			withKing(false, function() off = probe(gap, l, N) end)
			withKing(true, function() on = probe(gap, l, N) end)
			local what = string.format("gap %.1f %s: off %d on %d of %d", gap, l, off, on, N)
			if os.getenv("KING_PROBE") then print(what) end
			expect.truthy(on * 2 <= off, what)
			expect.truthy(on <= (gap < 0.5 and 15 or 6), what)
		end
	end
end)

test("field.king: a kubb straight behind the king, no safe stance: the widest, and said so", function()
	withKing(true, function()
		local s = baton({ k("f1", "B", 0, 4.3), kingAt(0, 4) }, { "f1" })
		for _, l in ipairs(LEVELS) do
			local d = cpu.decide(s, autothrow.rng(1), l)
			expect.eq(d.why.play, "field.king", l)
			expect.eq(d.why.facts.kingSafe, false, l)
			expect.truthy(d.why.facts.kingClear < 0, l)
			expect.truthy(d.why.facts.kingMargin > d.why.facts.kingClear, l .. ": wider than straight behind")
			expect.near(math.abs(d.intent.stance.x), autothrow.tune.halfWidth, 1e-9, l .. ": from a stake's end")
		end
	end)
end)

-- A kubb 0.15 m off the middle, 0.3 m past the king: straight behind it the line passes the
-- king 0.15 m across, too near (read.kingMargin needs about 0.25 there); further out
-- along the line it is safe. The stance moves out on its own side, the target stays.
test("field.king: an offset kubb, a safe stance exists and is chosen", function()
	withKing(true, function()
		local s = baton({ k("f1", "B", 0.15, 4.3), kingAt(0, 4) }, { "f1" })
		local kt = cpu.tune.king
		expect.truthy(read.kingMargin(s, 0.15, 0, 0.15, 4.3, kt) < 0, "straight behind is not safe")
		for _, l in ipairs(LEVELS) do
			local d = cpu.decide(s, autothrow.rng(1), l)
			expect.eq(d.why.play, "field.king", l)
			expect.eq(d.why.facts.kingSafe, true, l)
			expect.eq(d.intent.on, "f1", l)
			expect.eq(d.why.facts.retarget, nil, l)
			expect.truthy(d.intent.stance.x > 0.15, l .. ": out on the kubb's own side")
			expect.truthy(read.kingMargin(s, d.intent.stance.x, d.intent.stance.y, d.intent.tx, d.intent.ty, kt) >= 0, l)
			expect.eq(cpu.text(d.why), "Stood where the baton's line passes wide of the king: moved along the line.")
		end
		-- and it topples the king less than straight behind does
		local off, on
		withKing(false, function() off = probe(0.3, "club", 40, 0.15) end)
		on = probe(0.3, "club", 40, 0.15)
		expect.truthy(on * 2 <= off and on <= 4, string.format("club: off %d on %d of 40", off, on))
	end)
end)

test("field.king: no safe stance at the nearest kubb, another kubb is thrown at", function()
	withKing(true, function()
		-- f1 straight behind the king (no safe stance); f2 well clear, further on
		local s = baton({ k("f1", "B", 0, 4.3), k("f2", "B", 1.8, 6), kingAt(0, 4) }, { "f1", "f2" })
		-- (pro's field.line already passes f1 by: its own stance search reads the king)
		for _, l in ipairs({ "beginner", "club" }) do
			local d = cpu.decide(s, autothrow.rng(1), l)
			expect.eq(d.intent.on, "f2", l)
			expect.eq(d.why.play, "field.king", l)
			expect.eq(d.why.facts.retarget, "f2", l)
			expect.eq(d.why.facts.kingSafe, true, l)
			expect.eq(cpu.text(d.why), "Stood where the baton's line passes wide of the king: moved another kubb.")
		end
		expect.eq(cpu.decide(s, autothrow.rng(1), "pro").intent.on, "f2", "pro")
	end)
end)

test("field.king: a line clear of the king is left as the level chose it", function()
	local s = baton({ k("f1", "B", 1, 5), kingAt(0, 4) }, { "f1" })
	for _, l in ipairs(LEVELS) do
		local off, on
		withKing(false, function() off = cpu.decide(s, autothrow.rng(1), l) end)
		withKing(true, function() on = cpu.decide(s, autothrow.rng(1), l) end)
		expect.eq(on.why.play, off.why.play, l)
		expect.truthy(on.why.facts.kingClear >= 0, l)
		expect.eq(on.intent.stance.x, off.intent.stance.x, l)
		expect.eq(on.intent.tx, off.intent.tx, l)
	end
end)

test("field.king: the king's own throw is unchanged", function()
	local s = baton({ kingAt(0, 4), k("o1", "A", 0, 2) }, { "king" }, true)
	for _, l in ipairs(LEVELS) do
		local off, on
		withKing(false, function() off = autothrow.choose(s, autothrow.rng(7), 1, l) end)
		withKing(true, function() on = autothrow.choose(s, autothrow.rng(7), 1, l) end)
		for _, key in ipairs({ "x", "y", "swivel", "loftDeg", "speed", "tumbleRate", "tilt" }) do
			expect.eq(on[key], off[key], l .. " " .. key)
		end
		expect.eq(cpu.last.why.facts.kingClear, nil, l .. ": the king shot is not weighed")
	end
end)

test("field.king: a base kubb's line past a kubb of the thrower's own half is moved", function()
	withKing(true, function()
		-- a field kubb left standing in the thrower's own half, right in front of the line to
		-- the base kubb (II.B.11: touching it forfeits the baton)
		local s = baton({ k("b3", "B", 1, 8, "base"), k("own", "A", 1, 1.5), kingAt(0, 4) }, { "b3" })
		local d = cpu.decide(s, autothrow.rng(1), "club")
		expect.eq(d.why.play, "field.king")
		expect.eq(d.why.facts.kingSafe, true)
		expect.truthy(read.kingMargin(s, d.intent.stance.x, d.intent.stance.y, d.intent.tx, d.intent.ty, cpu.tune.king) >= 0)
	end)
end)
