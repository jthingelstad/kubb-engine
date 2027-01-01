-- The live check takes honest play (1.5.0; docs/SESSION.md "A shared match you do not have
-- to trust"): every person's throw from the Gym's recorded hand (tools/gym/human-model-0.13.json,
-- its misses x2, x1 and x0.5) passes check.throw, and the same throw bent a little does
-- not. The golden corpus's every throw and baton to go is held to the check as the corpus is
-- played (tests/golden/drive.lua, `make golden-check`); tools/trustcheck.lua does both
-- natively and times them.
import "session/session"
import "session/check"
import "session/json"
tw.web.session.useTune("pointer")
local check, json = tw.web.check, tw.web.json
local tc = dofile("tools/trustcheck.lua")

test("the recorded hand at x2, x1 and x0.5: every throw passes the live check", function()
	local r = tc.hand { matches = 3, hands = { 2, 1, 0.5 }, seed = 1 }
	expect.truthy(r.checked > 150, "throws checked: " .. r.checked)
	local whys = {}
	for _, w in ipairs(r.refused) do whys[#whys + 1] = string.format("x%g seed %d seq %d: %s", w.scale, w.seed, w.seq, w.why) end
	expect.eq(#r.refused, 0, table.concat(whys, "; "))
	local st = tc.stats(r.ms)
	print(string.format("      %d throws from the recorded hand, every one taken; the check %.2f ms mean, %.2f at the most",
		st.n, st.mean, st.max))
end)

test("the recorded hand's throws bent a little are refused", function()
	-- the throws the hand makes, each with one number pushed off what its swing gives
	local bent, refused = 0, 0
	local S = tw.web.session.Session
	tc.install(function(kind, _, _, a, s)
		if kind ~= "person" or bent >= 60 then return end
		for _, f in ipairs { { "speed", 1.08 }, { "loft", 1.05 }, { "swivel", 0.03, true } } do
			local b = json.decode(json.encode(a))
			if f[3] then b.launch[f[1]] = b.launch[f[1]] + f[2] else b.launch[f[1]] = b.launch[f[1]] * f[2] end
			bent = bent + 1
			if not check.throw(s, b).ok then refused = refused + 1 end
		end
	end)
	local ok, err = pcall(tc.hand, { matches = 1, hands = { 1 }, seed = 2 })
	tc.uninstall()
	assert(ok, err)
	expect.truthy(S and bent >= 30, "bent: " .. bent)
	expect.eq(refused, bent, "every bent throw refused")
end)
