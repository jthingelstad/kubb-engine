-- Mistakes on purpose: tools/lint.mjs fails unless it finds each line marked PLANTED and
-- nothing on the others. Never loaded.
import "core/world"

local world, plan = tw.world, tw.plan
local Thing = {}

function Thing:roll(n) return n end

function Thing:go(speed)
	local w = world.new { surface = "grass" }
	world.step(w)
	world.stpe(w)                                 -- PLANTED a module's function, by its local
	tw.world.isAtRset(w)                          -- PLANTED the same through tw
	local share = plan.tune.aimHieghtShare        -- PLANTED a setting
	local t = plan.tune
	share = share or t.aimHeightShare
	share = share or t.aimHeigthShare             -- PLANTED a setting, by a local of a local
	t.aimHeightShare = share
	t.aimHeihgtShare = share                      -- PLANTED a setting written
	local arc = plan.sharedArcFor(speed, 1, 2, 3, 4, 5, 6, 7, 8)  -- PLANTED more arguments than it takes
	self:roll(sped)                               -- PLANTED a local
	self:rol(speed)                               -- PLANTED a method
	-- a comment may say self:anything() and tw.world.anything
	return ("%d"):format(share or arc)
end

-- t here is an argument, not the settings above
function Thing.sum(t) return t.anything end

return Thing
