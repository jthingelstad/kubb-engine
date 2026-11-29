-- Loads the engine's core (core/) for the tools/mjref Lua scripts, with
-- the same import shim as tools/batonprobe.lua, and returns the helpers they
-- share: json, cases and the mode's surface.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
local sourceDir = here .. "/../.."
local imported = {}
function import(name)
	if imported[name] then return nil end
	imported[name] = true
	return assert(loadfile(sourceDir .. "/" .. name .. ".lua"))()
end
import "core/tw"
import "core/world"
import "core/collide"
import "core/flight"
import "core/drill"
import "core/throwplan"

-- The pieces (1.7.0, tools/pieces.lua): by default the web's and the iPhone's (tune/faithful.lua
-- and tune/faithfulplan.lua as tune/pointer.lua applies them), --core the core's (the Playdate's);
-- export.lua gives MuJoCo the shapes and masses of whichever
local piecesMode = dofile(here .. "/../pieces.lua")(arg, sourceDir)

-- --set mod.key=value (anywhere in arg, as often as wanted): a tune for this run, put in
-- before anything is made (world., body., collide., plan., ...): with body.batonEnd or
-- body.bevel on, export.lua gives MuJoCo the matching shapes (a cylinder, a bevelled box)
for i = 1, #arg do
	if arg[i] == "--set" then
		local mod, key, v = arg[i + 1]:match("^(%w+)%.([%w_]+)=(.+)$")
		local t = assert(tw[mod] and tw[mod].tune, "no tune table " .. tostring(mod))
		assert(t[key] ~= nil, "no " .. mod .. ".tune." .. key)
		t[key] = tonumber(v) or v
	end
end

local M = {}
M.pieces = piecesMode
M.json = dofile(here .. "/json.lua")
M.cases = dofile(here .. "/cases.lua")

-- The surface table for a mode. "mech": the flat plane (no texture) without
-- the turf's dig and bite, the mechanics MuJoCo can also model; rolling
-- resistance (roll) stays, MuJoCo has it too. "game": the surface as played.
function M.surface(name, mode)
	local s = tw.world.surfaces[name]
	if mode == "game" then return s end
	local flat = {}
	for k, v in pairs(s) do flat[k] = v end
	flat.texture, flat.dig, flat.bite = nil, 0, 0
	return flat
end

-- The case list a run uses: cases.all(), or with `--cases drive` (anywhere in arg) the
-- drive cases alone (cases.drive, 0.16.0), `--per n` throws a setting; `--cases column` the
-- columns and piles of kubb on kubb (cases.column, 0.18); `--cases tipped` a baton tipped
-- lower end first into a touching column (cases.tipped).
function M.list()
	local which, per = "all", nil
	for i = 1, #arg do
		if arg[i] == "--cases" then which = arg[i + 1] end
		if arg[i] == "--per" then per = tonumber(arg[i + 1]) end
	end
	if which == "drive" then return M.cases.drive(per) end
	if which == "column" then return M.cases.column() end
	if which == "tipped" then return M.cases.tipped() end
	return M.cases.all()
end

return M
