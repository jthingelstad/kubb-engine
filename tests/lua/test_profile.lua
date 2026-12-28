-- core/profile: the tune profiles, and the two caches a profile can switch on (core/carrycache,
-- core/raisecache), which must give the engine's own answers. The cache tests came with the
-- caches from the Playdate game (its tests/lua/test_carrycache.lua and test_raisecache.lua).
import "core/profile"
import "core/autothrow"

local profile, raising, pitch = tw.profile, tw.raising, tw.pitch

local function using(name, fn)
	local undo = profile.use(name)
	local ok, err = pcall(fn)
	undo()
	if not ok then error(err, 0) end
end

test("every profile names fields the engine has, of the same type, and undoes exactly", function()
	for name, p in pairs(profile.profiles) do
		local before = {}
		for i, s in ipairs(p.set) do
			local t, key = profile.locate(s[1])
			expect.truthy(t[key] ~= nil, name .. ": the engine has no " .. s[1])
			before[i] = t[key]
		end
		local fns = { tw.flight.speedForCarry, raising.options, raising.obstruction }
		using(name, function()
			expect.eq(profile.current, name)
			for i, s in ipairs(p.set) do
				local t, key = profile.locate(s[1])
				expect.eq(type(t[key]), type(before[i]), s[1])
			end
		end)
		expect.eq(profile.current, nil)
		for i, s in ipairs(p.set) do
			local t, key = profile.locate(s[1])
			expect.eq(t[key], before[i], s[1] .. " restored")
		end
		expect.eq(tw.flight.speedForCarry, fns[1])
		expect.eq(raising.options, fns[2])
		expect.eq(raising.obstruction, fns[3])
	end
end)

test("handheld: the Playdate's settings, as it made them by hand before 3.3.2", function()
	using("handheld", function()
		expect.eq(tw.cpu.raising.pro, "apart")
		expect.eq(tw.cpu.tune.king.step, 0.3)
		expect.eq(tw.names.max, tw.namegen.max.player)
		expect.truthy(tw.flight.speedForCarry ~= profile.engine.speedForCarry, "carry cache on")
		expect.truthy(raising.options ~= profile.engine.options, "raise cache on")
	end)
end)

test("a second profile is refused until the first is undone; an unknown one is refused", function()
	using("handheld", function()
		expect.truthy(not pcall(profile.use, "handheld"))
	end)
	expect.truthy(not pcall(profile.use, "nosuch"))
	expect.eq(profile.current, nil)
end)

test("inverse carry reuses both results only for the last complete default-law question", function()
	local calls = 0
	local flight = { tune = { g = 9.81, carryStep = 0.01 } }
	function flight.speedForCarry()
		calls = calls + 1
		return calls, -calls
	end
	local carry = tw.carrycache.wrap(flight)
	local function check(n, R, angle, height, drag, law)
		local speed, time = carry(R, angle, height, drag, law)
		expect.eq(speed, n)
		expect.eq(time, -n)
	end
	check(1, 3, 0.15, 0.5, 0.03)
	check(1, 3, 0.15, 0.5, 0.03)
	check(2, 4, 0.15, 0.5, 0.03)
	check(3, 4, 0.16, 0.5, 0.03)
	check(4, 4, 0.16, 0.6, 0.03)
	check(5, 4, 0.16, 0.6, 0.04)
	flight.tune.g = 8
	check(6, 4, 0.16, 0.6, 0.04)
	flight.tune = { g = 8, carryStep = 0.02 }
	check(7, 4, 0.16, 0.6, 0.04)
	local law = { g = 3.71, drag = 0.01 }
	check(8, 4, 0.16, 0.6, 0.04, law)
	law.drag = 0
	check(9, 4, 0.16, 0.6, 0.04, law)
	check(7, 4, 0.16, 0.6, 0.04)
	check(10, 3, 0.15, 0.5, 0.03)
end)

test("the cached inverse carry matches the engine's speed and time exactly", function()
	using("handheld", function()
		local stock, cached = profile.engine.speedForCarry, tw.flight.speedForCarry
		for _, R in ipairs { 1, 1.5, 3, 5, 8 } do
			for _, angle in ipairs { -0.02, 0, 0.1, 0.6 } do
				for _, drag in ipairs { 0, 0.03, 0.1 } do
					local speed, time = stock(R, angle, 0.6, drag)
					for _ = 1, 2 do
						local v, t = cached(R, angle, 0.6, drag)
						expect.eq(v, speed)
						expect.eq(t, time)
					end
				end
			end
		end
	end)
end)

-- Ask the cached predicate and the engine about the identical candidate,
-- including the blocker id. Test at both sides of the contact tolerance.
local raw = profile.engine.obstruction
local function compare(ctx, points)
	local check
	local decide
	decide, check = tw.raisecache.wrap(function(_, c)
		for i, p in ipairs(points) do
			expect.eq(check(p, c), raw(p, c), "candidate " .. i)
		end
	end, raw)
	decide(nil, ctx)
	return function(p) return check(p, ctx) end
end

test("cached raise checks keep contacts, stakes, king and blocker order", function()
	local side = pitch.kubbSide
	local pos = raising.pose
	local c = { king = pos(0, 4, true), others = {
		{ id = "a", pose = pos(0, 2, true) },
		{ id = "b", pose = pos(0, 2, true) },
		{ id = "c", pose = pos(-2.5, 4, true) },
	} }
	local points = { pos(0, 0, true), pos(1, 0, true), pos(0, 4, true), pos(0, 2, true), pos(-2.5, 4, true) }
	for i = -20, 20 do
		points[#points + 1] = pos(side + i * 1e-7, 2, true)
		points[#points + 1] = pos(-2.5 + pitch.stakeRadius + side / 2 + i * 1e-7, 4, true)
	end
	-- Also centre the cache on the kubbs and on the stake. With the
	-- king as origin those contacts take the far-candidate fallback.
	for _, centre in ipairs { points[4], points[5] } do
		local nearby = { centre, centre, centre }
		for _, q in ipairs(points) do nearby[#nearby + 1] = q end
		compare(c, nearby)
	end
	local after = compare(c, points)
	c.others[1].pose.x = 1
	expect.eq(after(pos(0, 2, true)), "b")
	c.obstacles = { { id = "post", x = 0, y = 2, hx = 0.04, hy = 0.04 } }
	compare(c, points)
end)

test("cached raise checks agree across rotated, leaning and lying neighbours", function()
	local random = tw.autothrow.rng(129).next
	for n = 1, 100 do
		local c = { king = raising.pose(0, 4, true, random()), others = {} }
		for i = 1, 7 do
			local q = raising.pose(random() - 0.5, 3.5 + random(), i % 2 == 1, 6 * random())
			if i == 2 then q.lean = -0.35 end
			c.others[i] = { id = i, pose = q }
		end
		local points = {}
		for i = 1, 100 do
			points[i] = raising.pose(random() - 0.5, 3.5 + random(), true, i <= 50 and n or -n)
		end
		compare(c, points)
	end
end)

test("session carries: reuse both answers only for an exact match, even across collisions", function()
	local calls = 0
	local flight = { tune = { g = 9.81, carryStep = 0.01 } }
	function flight.speedForCarry()
		calls = calls + 1
		return calls, -calls
	end
	local carry = tw.carrycache.session(flight)
	local function check(n, R, angle, height, drag, law)
		local speed, time = carry(R, angle, height, drag, law)
		expect.eq(speed, n)
		expect.eq(time, -n)
	end
	check(1, 3, 0.15, 0.5, 0.03)
	check(2, 4, 0.15, 0.5, 0.03)
	check(1, 3, 0.15, 0.5, 0.03)
	-- The same slot with slightly different inputs must miss.
	check(3, 3 + 1e-9, 0.15, 0.5, 0.03)
	check(4, 3, 0.15, 0.5, 0.03)
	check(5, 3, 0.15 + 1e-9, 0.5, 0.03)
	check(6, 3, 0.15, 0.6, 0.03)
	check(7, 3, 0.15, 0.6, 0.04)
	flight.tune.g = 8
	check(8, 3, 0.15, 0.6, 0.04)
	flight.tune.carryStep = 0.02
	check(9, 3, 0.15, 0.6, 0.04)
	local law = { g = 3.71, drag = 0.01 }
	check(10, 3, 0.15, 0.6, 0.04, law)
	law.drag = 0
	check(11, 3, 0.15, 0.6, 0.04, law)
	check(9, 3, 0.15, 0.6, 0.04)
end)
