-- Offline trial. Only Black & White uses the lighter Playdate set. The host
-- chooses its input tune once, before creating a session or replay.
import "tune/pointer"
import "core/scenes"

local pointer = tw.tune.pointer
local tune = { dial = pointer.dial, throw = pointer.throw }

local law = { simplePieces = true, g = tw.world.tune.g, drag = 1, pieceDrag = tw.tune.faithfulplan.coreDrag }
function tune.apply()
	pointer.apply()
	tw.scenes.get("bw").law = law
end

tw.tune.monochrome = tune
