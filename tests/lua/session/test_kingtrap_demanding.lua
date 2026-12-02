-- The scripted new player (tools/kingtrap.lua; docs/SESSION.md "The king out of the line"):
-- a person against the club computer who only ever swings at the middle of the power band
-- with the aim the engine offers, the first three turns a side, the demanding scenes at twenty
-- seeds each. No early king from the aim offered, no line offered through the king, no kubb
-- thrown in pushed out by the circle's place to one side, and the live check takes every
-- throw (the stance offered to keep the king out of the line is not set by hand). On the
-- aim offered before 2026-12-02 (`--off`) the same script felled the king early 26 times
-- in the 180 matches of every scene, with 333 of 435 batons at field kubbs lined up
-- through it. The three files split the scenes for CI's shards.
import "session/session"
tw.web.session.useTune("pointer")
local kt = dofile("tools/kingtrap.lua")

test("the scripted new player, demanding scenes, 20 seeds, 3 turns: the king out of the line", function()
	local total, rows = kt.run { seeds = 20, turns = 3, scenes = { "tournament", "court", "snow" }, check = true }
	for _, x in ipairs(rows) do
		local r = x.row
		print(string.format("      %-10s batons at field kubbs %3d, lined through the king %d, early kings %d, kubbs in %d of %d",
			x.scene, r.field, r.lined, r.early, r.tossed - r.out, r.tossed))
	end
	expect.truthy(total.field > 100, "batons at field kubbs: " .. total.field)
	expect.eq(total.lined, 0, "batons offered a line through the king")
	expect.eq(total.early, 0, "early kings")
	expect.eq(total.kingHit, 0, "kings felled by the person")
	expect.eq(total.out, 0, "kubbs thrown in that came to rest out")
	expect.eq(total.refused, 0, "throws the live check refused: " .. table.concat(kt.whys, "; "))
	expect.truthy(total.checked > 300, "throws checked: " .. total.checked)
end)
