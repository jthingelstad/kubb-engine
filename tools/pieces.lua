-- The pieces a measuring tool throws with (1.7.0). Since 1.7.0 the web's and the
-- iPhone's tune (tune/pointer.lua's apply, which tune/touch.lua takes) puts in the faithful
-- pieces, tune/faithful.lua, and the plan's and the computer's values for them,
-- tune/faithfulplan.lua; the Playdate vendors core/ alone and keeps the core's defaults.
-- A tool that loads the core by itself (no session, no useTune) measures what the web and
-- the iPhone play only if it applies the same two, so every such tool calls this first,
-- before it makes any world:
--
--   local pieces = dofile(<tools dir> .. "/pieces.lua")(arg)
--
-- It takes its flags out of arg (so the tool's own parser never sees them) and applies:
--   (none)       tune/faithful.lua and tune/faithfulplan.lua: the web and the iPhone
--   --faithful   the same (the flag from before 1.7.0, when the default was the core's)
--   --pieces     tune/faithful.lua alone: the pieces with the core's plan and hand
--   --core       nothing: the core's defaults, what the Playdate plays
-- and returns "web", "pieces" or "core". It needs the tool's global import (the shim every
-- tool defines) and tw. Given sourceDir (the engine's folder), an engine whose
-- tune/pointer.lua does not apply the set (any before 1.7.0) gets "core", what its web played.
return function(arg, sourceDir)
	local seen = {}
	for k = #arg, 1, -1 do
		local a = arg[k]
		if a == "--core" or a == "--pieces" or a == "--faithful" then
			seen[a] = true
			table.remove(arg, k)
		end
	end
	assert(not (seen["--core"] and (seen["--pieces"] or seen["--faithful"])),
		"pieces: --core is the core's defaults; it does not go with --pieces or --faithful")
	local mode = seen["--core"] and "core" or seen["--pieces"] and "pieces" or "web"
	-- an engine whose pointer tune does not apply the set (before 1.7.0; the Gym's --engine,
	-- gym compare's refs): its web played the core's pieces, so that is what is measured
	if mode ~= "core" and sourceDir and io and io.open then
		-- (a file the host cannot open, as under wasmoon, is this checkout's: not checked)
		local f = io.open(sourceDir .. "/tune/pointer.lua", "r")
		if f then
			local text = f:read("a") or ""
			f:close()
			if not text:find("tw.tune.faithful.apply()", 1, true) then return "core" end
		end
	end
	if mode ~= "core" then
		import "tune/faithful"
		tw.tune.faithful.apply()
	end
	if mode == "web" then
		import "tune/faithfulplan"
		tw.tune.faithfulplan.apply()
	end
	return mode
end
