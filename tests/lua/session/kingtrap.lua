-- The scripted new player (tools/kingtrap.lua; docs/SESSION.md "The king out of the line"):
-- a person against the club computer who only ever swings at the middle of the power band
-- with the aim the engine offers, the first three turns a side, twenty seeds of every scene.
-- No early king from the aim offered, no line offered through the king, no kubb thrown in
-- pushed out by the circle's place to one side, and the live check takes every throw (the
-- stance offered to keep the king out of the line is not set by hand). On the aim offered
-- before 2026-12-02 (`--off`) the same script felled the king early 26 times in the 180
-- matches of every scene, with 333 of 435 batons at field kubbs lined up through it.
--
-- Six files (test_kingtrap_<group>_<half>.lua) run it, so no one is long in CI's shards:
-- three groups of three scenes, seeds 1 to 10 and 11 to 20 of each. Each half holds half
-- of what a group's twenty seeds held before the split (2026-12-21).
import "session/session"
tw.web.session.useTune("pointer")
local kt = dofile("tools/kingtrap.lua")

local GROUPS = {
	everyday = { "day", "beach", "night" },
	unreal = { "bw", "neon", "mars" },
	demanding = { "tournament", "court", "snow" },
}

function kingtrapHalf(group, half)
	local first = half == 1 and 1 or 11
	test(string.format("the scripted new player, %s scenes, seeds %d to %d, 3 turns: the king out of the line",
		group, first, first + 9), function()
		local total, rows = kt.run { seeds = 10, first = first, turns = 3, scenes = GROUPS[group], check = true }
		for _, x in ipairs(rows) do
			local r = x.row
			print(string.format("      %-10s batons at field kubbs %3d, lined through the king %d, early kings %d, kubbs in %d of %d",
				x.scene, r.field, r.lined, r.early, r.tossed - r.out, r.tossed))
		end
		expect.truthy(total.field > 50, "batons at field kubbs: " .. total.field)
		expect.eq(total.lined, 0, "batons offered a line through the king")
		expect.eq(total.early, 0, "early kings")
		expect.eq(total.kingHit, 0, "kings felled by the person")
		expect.eq(total.out, 0, "kubbs thrown in that came to rest out")
		expect.eq(total.refused, 0, "throws the live check refused: " .. table.concat(kt.whys, "; "))
		expect.truthy(total.checked > 150, "throws checked: " .. total.checked)
	end)
end
