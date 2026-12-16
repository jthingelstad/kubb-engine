-- Exercise the experimental play without changing the default in either host.
import "session/session"
tw.web.session.useTune("pointer")

test("the faithful Pro keeps the grass corner off until proven", function()
	expect.eq(tw.autothrow.tune.inkast.pro.corner, 0)
end)

local function trial()
	local s = { kind = "toss", side = "B", surface = "grass", lineY = 0, forwardY = 0,
		of = 5, n = 1, roundOf = 5, roundN = 1, pieces = {
			{ id = "a1", kind = "kubb", role = "field", half = "A", x = 2.1, y = 4.5 },
		} }
	local function plan()
		return tw.cpu.decide(s, tw.autothrow.rng(5), "pro").intent
	end
	local first = plan()
	expect.eq(first.tx, 2.30)
	expect.eq(first.ty, 4.12)
	s.pieces[2] = { id = "a2", kind = "kubb", role = "field", half = "A",
		x = 2.31, y = 4.18, toppled = true }
	s.roundN, s.n = 2, 2
	local beside = plan()
	expect.near(beside.tx, 2.24, 1e-9)
	expect.eq(beside.ty, 4.18)
	s.roundN, s.roundOf, s.rethrow = 1, 4, true
	local retry = plan()
	expect.eq(retry.tx, 1.95)
	expect.eq(retry.ty, 4.55)
end

test("the experimental grass corner includes standing carryover", function()
	local pro = tw.autothrow.tune.inkast.pro
	local saved = pro.corner
	pro.corner = 1
	local ok, err = pcall(trial)
	pro.corner = saved
	if not ok then error(err) end
end)
