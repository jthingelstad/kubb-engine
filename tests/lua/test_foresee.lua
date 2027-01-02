-- Playing the attack out before standing the kubbs (core/foresee, raise.ahead): switched off it
-- changes nothing; switched on it is repeatable, leaves the match it looks at alone, and is
-- never a person's side's.
import "core/tw"
import "core/match"
import "core/autothrow"
import "core/foresee"
import "core/ground"

local cpu, match, autothrow, foresee, world = tw.cpu, tw.match, tw.autothrow, tw.foresee, tw.world
local K = cpu.tune.foresee

local function level(v, fn)
	local was = K.pro
	K.pro = v
	local ok, err = pcall(fn)
	K.pro = was
	if not ok then error(err, 0) end
end

-- a seeded match between two pros (or a pro and a person) up to throw `to`, as one line of text
local function play(seed, to, sides)
	local m = match.new { cpu = sides or { "A", "B" }, teams = {
		A = { name = "A", players = { { name = "P", id = "a", level = "pro" } } },
		B = { name = "B", players = { { name = "Q", id = "b", level = "pro" } } } } }
	local r, out = autothrow.rng(seed), {}
	for _ = 1, to do
		if match.over(m) then break end
		local s = match.setup(m)
		if not s then break end
		for _, e in ipairs(m.settled and m.settled.list or {}) do out[#out + 1] = tostring(e.which) end
		local a = autothrow.choose(s, r, 1, "pro")
		local w = world.new { surface = s.surface, pieces = match.worldPieces(s), ground = m.ground, side = s.side }
		autothrow.launch(w, s, a)
		world.run(w)
		match.resolve(m, world.result(w), not a.legal)
		for _, p in ipairs(s.pieces) do out[#out + 1] = string.format("%s %.9f %.9f", p.id, p.x, p.y) end
	end
	return table.concat(out, ";")
end

local function counted(fn)
	local was, n = foresee.policy, 0
	foresee.policy = function(...) n = n + 1; return was(...) end
	local ok, err = pcall(fn)
	foresee.policy = was
	if not ok then error(err, 0) end
	return n
end

test("foresee: switched off for every level, and nothing played out", function()
	for _, l in ipairs { "beginner", "club", "pro" } do expect.eq(K[l], 0) end
	expect.eq(counted(function() play(5, 16) end), 0)
end)

test("foresee: the same match every time, and it does play the attack out", function()
	level(1, function()
		local a, b
		local n = counted(function() a = play(5, 22) end)
		b = play(5, 22)
		expect.truthy(n > 0, "never asked")
		expect.eq(a, b)
	end)
end)

test("foresee: the match it looks at is left as it was", function()
	level(1, function()
		local was, looked = foresee.policy, 0
		local function text(t, seen)
			if type(t) ~= "table" then return type(t) == "function" and "f" or tostring(t) end
			if seen[t] then return "^" end
			seen[t] = true
			local keys, o = {}, {}
			for k in pairs(t) do if type(k) ~= "table" then keys[#keys + 1] = k end end
			table.sort(keys, function(x, y) return tostring(x) < tostring(y) end)
			for _, k in ipairs(keys) do o[#o + 1] = tostring(k) .. "=" .. text(t[k], seen) end
			return "{" .. table.concat(o, ",") .. "}"
		end
		foresee.policy = function(m, own, l)
			local before = text(m, {})
			local p = was(m, own, l)
			looked = looked + 1
			expect.eq(text(m, {}), before)
			return p
		end
		local ok, err = pcall(play, 5, 22)
		foresee.policy = was
		if not ok then error(err, 0) end
		expect.truthy(looked > 0)
	end)
end)

test("foresee: a person's kubbs are never stood by it", function()
	level(1, function()
		expect.eq(counted(function() play(5, 22, {}) end), 0)
	end)
end)
