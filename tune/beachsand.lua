-- Offline Beach trial. Use the ordinary touch dial and the candidate ground
-- solver for loose sand displaced by an impact. Choose before session.new.
import "tune/pointer"

local pointer = tw.tune.pointer
local tune = { dial = pointer.dial, throw = pointer.throw }

function tune.apply()
	pointer.apply()
	tw.world.tune.sandCraters = 1
end

tw.tune.beachsand = tune
