-- The Gym's people (tools/gym/human.lua, model 3's `people`): the same numbers draw the same
-- person, people differ, and a person's misses follow what they throw at.
local here = (arg and arg[0] or ""):match("^(.*)/[^/]*$") or "."
local human = dofile(here .. "/../../tools/gym/human.lua")
import "core/autothrow"
local rng = tw.autothrow.rng
local model = human.load(here .. "/../../tools/gym/human-model.json")

test("a person is drawn from the seed, and two differ", function()
	local a, b, c = human.person(model, rng(5)), human.person(model, rng(5)), human.person(model, rng(6))
	expect.eq(a.size, b.size)
	expect.eq(a.field.releaseHabit, b.field.releaseHabit)
	expect.truthy(a.size ~= c.size and a.field.releaseHabit ~= c.field.releaseHabit)
	expect.eq(a.field.releaseHabit, a.base.releaseHabit) -- one habit with a baton, whatever it is thrown at
end)

test("a model without people has no person", function()
	local old = human.load(here .. "/../../tools/gym/human-model-0.13.json")
	expect.eq(human.person(old, rng(5)), nil)
end)

test("a steadier person misses by less, and the same seven numbers are drawn", function()
	local sol = { back = 110, release = 90, projectile = "baton" }
	local part = human.part(model, "club", "baton")
	local function miss(size, target)
		local who = human.person(model, rng(5))
		who.size, who.field.releaseHabit, who.base.releaseHabit = size, 0, 0
		local r, sum = rng(9), 0
		for _ = 1, 400 do
			sum = sum + math.abs(human.swing(sol, part, r, {}, who, target).releaseAngle - sol.release - who[target].release.mid)
		end
		return sum / 400, r.next()
	end
	local tight, n1 = miss(0.5, "field")
	local loose, n2 = miss(2, "field")
	local base, n3 = miss(1, "base")
	expect.truthy(tight < loose * 0.4, "a steady hand misses by less")
	expect.truthy(base > 0)
	expect.eq(n1, n2)
	expect.eq(n1, n3)
end)
