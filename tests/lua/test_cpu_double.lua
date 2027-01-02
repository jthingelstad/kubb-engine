-- field.double (core/cpu, built switched off): the turn's last kubb laid in front of a base
-- kubb, and the two thrown at as one once no other field kubb stands.
import "core/tw"
import "core/cpu"
import "core/throwplan"

local cpu, autothrow = tw.cpu, tw.autothrow

local function k(id, x, y, role) return { id = id, kind = "kubb", role = role or "field", half = "B", x = x, y = y, toppled = false } end

local function bases()
	local out = {}
	for i = 1, 5 do out[i] = k("b" .. i, -2 + (i - 1) * 0.9, 8, "base") end
	return out
end

local function baton(field)
	local pieces, targets = bases(), {}
	for _, f in ipairs(field) do pieces[#pieces + 1] = f; targets[#targets + 1] = f.id end
	return { kind = "baton", side = "A", lineY = 0, forwardY = 0, batonId = "baton1", pieces = pieces, targets = targets, surface = "grass" }
end

local function toss(field, n, of)
	local pieces = bases()
	for _, f in ipairs(field) do pieces[#pieces + 1] = f end
	return { kind = "toss", side = "A", lineY = 0, forwardY = 0, kubb = "a1", pieces = pieces, of = of, n = n, surface = "grass" }
end

local function on(fn)
	local d, old = cpu.tune.double, cpu.tune.double.pro
	d.pro = 1
	local ok, err = pcall(fn)
	d.pro = old
	if not ok then error(err, 0) end
end

test("field.double: switched off at every level", function()
	for _, l in ipairs({ "beginner", "club", "pro" }) do expect.eq(cpu.tune.double[l], 0, l) end
	local d = cpu.decide(toss({}, 1, 1), autothrow.rng(1), "pro")
	expect.truthy(d.why.play ~= "field.double", "no double laid while it is off")
end)

test("field.double: the last kubb of the turn goes in front of a base kubb", function()
	on(function()
		local d = cpu.decide(toss({}, 1, 1), autothrow.rng(1), "pro")
		expect.eq(d.why.play, "field.double")
		expect.near(d.intent.ty, 8 - cpu.tune.double.gap, 1e-9, "a little in front of the baseline")
		local first = cpu.decide(toss({}, 1, 2), autothrow.rng(1), "pro")
		expect.truthy(first.why.play ~= "field.double", "the first of two is not the last")
	end)
end)

test("field.double: the last field kubb and the base kubb behind it, lined up", function()
	on(function()
		-- a little to one side of the base kubb, so the stance has to move to line them up
		local d = cpu.decide(baton({ k("f1", 0.75, 7.6) }), autothrow.rng(1), "pro")
		expect.eq(d.why.play, "field.double")
		expect.eq(d.why.facts.double, "b4")
		local st, f = d.intent.stance, { x = 0.75, y = 7.6 }
		local x8 = st.x + (f.x - st.x) * (8 - st.y) / (f.y - st.y)
		expect.near(x8, 0.7, 0.07, "the line goes on into the base kubb")
	end)
end)

test("field.double: not while another field kubb stands", function()
	on(function()
		local d = cpu.decide(baton({ k("f1", 0.7, 7.75), k("f2", -1.5, 5) }), autothrow.rng(1), "pro")
		expect.eq(d.why.facts.on, "f2", "the other field kubb first")
		expect.eq(d.why.facts.double, nil)
	end)
end)

test("field.double: a toss that does not say its place in the turn is decided without it", function()
	on(function()
		local d = cpu.decide(toss({}, nil, nil), autothrow.rng(1), "pro")
		expect.truthy(d.why.play ~= "field.double", "the last kubb is not known")
	end)
end)
