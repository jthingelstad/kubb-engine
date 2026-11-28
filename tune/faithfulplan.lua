-- The throw plan's side of the faithful pieces (2026-11-28, built switched off with them;
-- docs/notes/throw.md "The aim with the real pieces"). Pure Lua. tune/faithful.lua puts the
-- pieces into the core's tables; this puts in what the plan and the flight must read from
-- those pieces, and nothing the pieces do not decide. No host applies it yet: the pull
-- request that switches the faithful set on adds `tw.tune.faithfulplan.apply()` beside
-- `tw.tune.faithful.apply()` (after it: it reads the masses that set gives), with a minor
-- version and `make golden`. The core's defaults are untouched, so the Playdate, which
-- vendors core/ alone, keeps the plan of 1.5.0 bit for bit.
--
-- What the plan reads from the pieces, and where:
--   the mass     the air's drag. flight.tune.dragK is k = 0.5 rho Cd A / m per kind, its
--                figures worked out for the core's masses (flight.tune.dragMass); a piece
--                of another mass has the same Cd A and k in inverse proportion. The aim
--                (flight.carry, plan.solve, drill.solveAt, autothrow.speedFor) and the
--                world's flight (b.dragK, set when a body is made) both read dragK, so
--                they stay one figure: a 320 g baton 0.00922 (0.0118 at 250 g), a 460 g
--                kubb 0.01687 (0.0194 at 400 g). Read from body.massOf, so it follows the
--                weights the set gives and nothing else
--   the end      nothing to set: the plan's arrival is timed to the leading end's face at
--                the baton's tip (hl + r, the same for the dome and the flat end), and the
--                square arrival brings it level and end on, the attitude the flat end's
--                face meets a kubb with (tools/aimprobe.lua: every clean throw from 1 to
--                8 m fells a lone kubb with the set as without it)
-- The square arrival's numbers (plan.tune square*), the levels and the meters stay the
-- core's: measured with the set and this, none had to differ (docs/notes/throw.md).
import "core/tw"
import "core/body"
import "core/flight"

local body, flight = tw.body, tw.flight

local tune = {}

-- the core's figures, as they were when this was loaded (apply replaces them)
local baseDrag = {}
for kind, k in pairs(flight.tune.dragK) do baseDrag[kind] = k end

-- The air's drag (1/m) for a thrown piece of kind as the pieces now are: the core's
-- flight.tune.dragK figure, scaled from the mass it was worked out for (dragMass) to the
-- mass body.massOf gives a new body of that kind. A piece of that mass keeps the figure
-- exactly.
function tune.dragFor(kind)
	local ft = flight.tune
	local k, m0, bk = baseDrag[kind], ft.dragMass[kind], body.kinds[kind]
	if not (k and m0 and bk) then return k end
	local m = body.massOf(kind, bk)
	if m == m0 then return k end
	return k * m0 / m
end

-- Put the plan's values for the pieces as they are into the core's tables. Applied once,
-- at start-up, after tune/faithful.lua's apply and before any world is made (a body takes
-- its drag when it is made). Idempotent.
local applied = false
function tune.apply()
	if applied then return end
	applied = true
	local dk = flight.tune.dragK
	local kinds = {}
	for kind in pairs(dk) do kinds[#kinds + 1] = kind end
	for _, kind in ipairs(kinds) do dk[kind] = tune.dragFor(kind) end
end

tw.tune = tw.tune or {}
tw.tune.faithfulplan = tune
