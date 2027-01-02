-- 4.4.0: Kubb's computer on the web and the apps has its own timing and club's own plays
-- (tune/faithfulplan); a mode that asks for the hand itself keeps the core's.
import "session/api"
import "tests/lua/session/helpers"
tw.web.session.useTune("pointer")
local A, C = tw.autothrow, tw.cpu

local function toss(hand)
	return { kind = "toss", side = "A", projectile = "kubb", pieces = {}, lineY = 0, forwardY = 0,
		kubb = "a1", surface = "grass", n = 1, of = 3, pressHand = hand }
end

test("every level presses looser in Kubb than in a mode", function()
	for level, looser in pairs { beginner = 2, club = 1.8, pro = 1.4 } do
		for _, k in ipairs { "power", "release" } do
			expect.near(A.tune.presses[level][k] / A.tune.modePresses[level][k], looser, 1e-9)
		end
	end
	for _, level in ipairs { "beginner", "club", "pro" } do
		expect.eq(A.tune.modePresses[level].drill, 1)
		expect.eq(A.tune.modePresses[level].king, 1)
	end
end)

test("the same inkast is timed by the mode's own errors", function()
	local function launch(hand) return A.choose(toss(hand), A.rng(11), 1, "pro").launch end
	local kubb, mode = launch(nil), launch("level")
	expect.truthy(kubb.speed ~= mode.speed or kubb.angle ~= mode.angle)
	-- with the mode's numbers in Kubb's place they are one throw
	local keep = A.tune.presses
	A.tune.presses = A.tune.modePresses
	local same = launch(nil)
	A.tune.presses = keep
	expect.eq(tw.web.json.encode(same), tw.web.json.encode(mode))
end)

test("club knows the three plays in Kubb and none of them in a mode", function()
	for _, play in ipairs { "line", "depth" } do
		expect.eq(C.knows(play, "club", toss(nil)), true)
		expect.eq(C.knows(play, "club", toss("level")), false)
		expect.eq(C.knows(play, "pro", toss("level")), true)
		expect.eq(C.knows(play, "beginner", toss(nil)), false)
	end
	expect.eq(C.raising.club, "par")
	expect.eq(C.modes.raising.club, "apart")
end)

test("a throw in Kubb shows one let-down at most, and is the same throw; a mode shows them all", function()
	local function short(hand)
		return { kind = "baton", side = "A", lineY = 0, forwardY = 0, batonId = "baton1", surface = "grass", pressHand = hand,
			pieces = { { id = "f", kind = "kubb", role = "field", half = "B", x = 0.5, y = 4, toppled = false } }, targets = { "f" } }
	end
	local keep, most, modeMost = A.tune.pressTries, 0, 0
	for seed = 1, 150 do
		A.tune.pressTries = 2
		local a = A.choose(short(nil), A.rng(seed), 1, "club")
		A.tune.pressTries = 256
		local all = A.choose(short(nil), A.rng(seed), 1, "club")
		most = math.max(most, #all.clock.attempts)
		expect.eq(#a.clock.attempts, math.min(2, #all.clock.attempts))
		expect.eq(a.clock.attempts[1].at, 0, "it starts at once")
		expect.near(a.clock.attempts[#a.clock.attempts].finish, a.clock.seconds, 1e-9)
		expect.eq(tw.web.json.encode(a.launch), tw.web.json.encode(all.launch), "the same throw")
		A.tune.pressTries = 1
		modeMost = math.max(modeMost, #A.choose(short("level"), A.rng(seed), 1, "club").clock.attempts)
	end
	A.tune.pressTries = keep
	expect.truthy(most > 2, "some throws take more tries")
	expect.truthy(modeMost > 1, "a mode's clock is whole")
end)

test("the other modes' computer knows none of the plays Kubb's has learned since", function()
	local C = tw.cpu
	for _, play in ipairs({ "double", "pack", "rehearse", "foresee" }) do
		local was = C.tune[play].on
		C.tune[play].on = 1
		for _, level in ipairs({ "beginner", "club", "pro" }) do
			expect.eq(C.knows(play, level, { pressHand = "standard" }), false, play .. " at " .. level)
		end
		C.tune[play].on = was
	end
end)
