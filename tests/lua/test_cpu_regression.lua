-- The computer player's regression: autothrow.choose's whole result, and where it leaves
-- the random stream, over tests/lua/cpucases.lua's setups, line for line against a
-- fixture. tests/fixtures/cpu/choose.txt is the engine as shipped (tools/cpufixture.lua
-- rewrote it in 0.12.0 when field.line and inkast.depth were switched on, and in 0.13.0
-- when the beginner's swing scale went from 1.6 to 2.2 and club's nervesDeg from 0.8 to 0.5,
-- and in 0.18.0 when field.drive was switched on at club and pro: a person's default line;
-- and in 1.5.0 when field.king was switched on at every level, the square arrival at club
-- and pro, and Choose was given its own stream: 243 of the 480 setups changed, 163 with the
-- square arrival's lean, 64 with a stance or a basket moved, 39 in the numbers alone);
-- tests/fixtures/cpu/choose-0.11.txt is 0.11.0's, which the engine must still match with
-- those plays switched off (docs/notes/computer-player.md, "How a play gets in"). Integers
-- and strings must match exactly. Floats must agree to one part in 10^9: the fixture
-- was written on one desktop and the test runs on others, whose maths libraries differ
-- in a result's last digit (docs/DETERMINISM.md: stock desktop Lua is for logic tests,
-- never for hashes). A choice that changed would move a number by far more than that.
import "core/tw"
import "core/autothrow"
import "core/cpu"

local here = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$") or "."
local root = here .. "/../.."

-- Two "path = value" lines that differ only in a float's last digits. An integer is
-- written without a point or an exponent (cpucases' num) and is never near, only equal.
local TOL <const> = 1e-9
local function near(g, w)
	if not g or not w then return false end
	local gp, gv = g:match("^(.-) = (.+)$")
	local wp, wv = w:match("^(.-) = (.+)$")
	if not gp or gp ~= wp then return false end
	if not (gv:find("[%.eEn]") and wv:find("[%.eEn]")) then return false end
	local a, b = tonumber(gv), tonumber(wv)
	if not a or not b then return false end
	local scale = math.max(1, math.abs(b))
	return math.abs(a - b) <= TOL * scale
end

-- Every line of tests/lua/cpucases.lua's setups against a fixture file.
local function against(file)
	local cases = dofile(root .. "/tests/lua/cpucases.lua")
	local got = cases.lines()
	local want = {}
	for line in io.lines(root .. "/tests/fixtures/cpu/" .. file) do want[#want + 1] = line end
	local case = "?"
	for i = 1, math.max(#got, #want) do
		local g, w = got[i], want[i]
		if w and w:match("^case ") then case = w end
		if g ~= w and not near(g, w) then
			error(string.format("%s line %d (%s): expected %s, got %s", file, i, case, tostring(w), tostring(g)))
		end
	end
	expect.eq(#got, #want, "lines")
	expect.truthy(#want > 10000, "the fixture is there")
end

-- 0.12.0's plays as shipped (field.line and inkast.depth, both at pro only), 0.13.0's
-- beginner, 1.2.0's inkast (the baskets nearer the line, kubbs out for now not counted)
-- 1.3.0's row (a later kubb aimed no deeper than the cap, inkast rowCap), its aim by the
-- baton's turn (plan.tune.aimByTurn) and its club (swingScale 1.5, tumbleSd 0.08), 1.5.0's
-- field.king, square arrival and Choose's own stream, 1.7.0's hand with its tilt apart from
-- its shake (autothrow.tune.tiltApart, tune.apart), 3.3.0's drill aimed where it lands
-- (autothrow.tune.aimLanding):
-- tests/fixtures/cpu/choose.txt, rewritten by tools/cpufixture.lua each time.
test("autothrow.choose matches the 3.3.0 fixture in every field", function()
	against("choose.txt")
end)

-- With every play 0.12.0 added switched off (cpu.tune's on = 0: field.king and Choose's own
-- stream, 1.5.0, among them; the square arrival's switch absent), the beginner's swing
-- scale at its 0.12 value (1.6) and club's nervesDeg, swing scale and tumbleSd at theirs
-- (0.8, 1.3, 0.06), the computer chooses
-- exactly as 0.11.0 did:
-- tests/fixtures/cpu/choose-0.11.txt is the fixture 0.11.0 wrote, untouched.
test("with the 0.12.0 plays off and 0.12's beginner and club, autothrow.choose matches the 0.11.0 fixture", function()
	local cpu, ss = tw.cpu, tw.autothrow.tune.swingScale
	local saved, beginner = {}, ss.beginner
	for name, p in pairs(cpu.tune) do saved[name] = p.on; p.on = 0 end
	ss.beginner = 1.6
	-- (0.18.0) the king shot's own mistakes, which 0.11 did not have
	local ks, kingSaved = tw.autothrow.tune.kingScale, {}
	for k, v in pairs(ks) do kingSaved[k] = v; ks[k] = 1 end
	local club = tw.autothrow.cpuLevel("club")
	local clubNerves, planNerves = club.nervesDeg, tw.plan.levels.club.nervesDeg
	club.nervesDeg, tw.plan.levels.club.nervesDeg = 0.8, 0.8
	-- (1.3.0) club's swing scale and tumble before the retune
	local clubSS, clubTumble, planTumble = ss.club, club.tumbleSd, tw.plan.levels.club.tumbleSd
	ss.club, club.tumbleSd, tw.plan.levels.club.tumbleSd = 1.3, 0.06, 0.06
	-- (1.2.0) the inkast reads count every kubb, and club and pro aim at the one basket
	local at = tw.autothrow.tune
	local skip, clubY, proY = at.inkastSkipOut, at.inkast.club.basketY, at.inkast.pro.basketY
	at.inkastSkipOut, at.inkast.club.basketY, at.inkast.pro.basketY = 0, nil, nil
	-- (1.3.0) a row's later kubb aimed level with the kubb it goes beside, however deep
	local clubCap, proCap = at.inkast.club.rowCap, at.inkast.pro.rowCap
	at.inkast.club.rowCap, at.inkast.pro.rowCap = 0, 0
	-- (1.5.0) the square arrival: no switch at all in 0.11's level tables (plan.squareFor
	-- reads an absent one as off), so their fields are 0.11's
	local sq = {}
	for name, lv in pairs(tw.plan.levels) do
		local c = tw.autothrow.cpuLevel(name)
		sq[lv], sq[c] = lv.square, c.square
		lv.square, c.square = nil, nil
	end
	-- (1.7.0) the hand's tilt apart from its shake: 0.11's tilt is the shake's
	local tiltApart = at.tiltApart
	at.tiltApart = 0
	-- (3.3.0) a drill aimed at its rest, not its landing
	local aimLanding = at.aimLanding
	at.aimLanding = 0
	-- Before 3.1 a bowl set the hand height.
	local ft = tw.flight.tune
	local pace, loft, aim = ft.nearDriveSpeed, ft.nearLoftDeg, ft.nearAimRef
	ft.nearDriveSpeed, ft.nearLoftDeg, ft.nearAimRef = ft.nearSpeed, 7, 0.203
	local ok, err = pcall(against, "choose-0.11.txt")
	ft.nearDriveSpeed, ft.nearLoftDeg, ft.nearAimRef = pace, loft, aim
	at.tiltApart = tiltApart
	at.aimLanding = aimLanding
	for t, v in pairs(sq) do t.square = v end
	at.inkastSkipOut, at.inkast.club.basketY, at.inkast.pro.basketY = skip, clubY, proY
	at.inkast.club.rowCap, at.inkast.pro.rowCap = clubCap, proCap
	for name, p in pairs(cpu.tune) do p.on = saved[name] end
	for k, v in pairs(kingSaved) do ks[k] = v end
	ss.beginner = beginner
	club.nervesDeg, tw.plan.levels.club.nervesDeg = clubNerves, planNerves
	ss.club, club.tumbleSd, tw.plan.levels.club.tumbleSd = clubSS, clubTumble, planTumble
	if not ok then error(err, 0) end
end)
