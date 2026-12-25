-- The sliced path's cost (docs/SESSION.md "Sliced throws"), run under wasmoon by
-- tools/slicebench.mjs (the web's Lua; the clock is the host's, __kubbClock). A measuring
-- tool: it changes nothing in the engine.
--
-- Part 1, the physics: each of tools/impactbench.lua's throws stepped to rest a slice a
-- frame (core/playback.advance with a budget of 2, 4 or 8 ms on the host's clock, as
-- session/slice runs it), the picture playing the recording from the start at real time,
-- one 60 Hz frame a slice, slowed around the hit as the clients play it (playback.speed).
-- Per throw and budget: the longest slice (ms), the slices to complete and the real time
-- then (s from the release), the throw's own length (s), the first hit's time, and the
-- least lead of the computation over the picture (s of the throw; negative: the picture
-- would have to hold or slow). Throws that start at the strike (col6, pile7) have no
-- flight to get ahead in: a real baton reaches a pile after 0.2 to 0.9 s of it. "phone" runs each budget at a third (a
-- phone about three times slower spends the same milliseconds on a third of the steps).
-- Part 2, the session: computer matches through kubbCall, each throw unsliced (the release
-- call) and sliced (the release call and every advance): the longest call, and the
-- bookkeeping (the sliced calls' time against the unsliced call's, the whole throw).
--
-- The pieces are the pointer tune's (since 1.7.0 the faithful set, tune/pointer.lua); --faithful,
-- which applied that set before 1.7.0, is accepted and changes nothing.
--   node tools/slicebench.mjs [--reps 3] [--budgets 2,4,8] [--parts physics,session]
--     [--only "cluster 5m,pile7 struck"] [--matches 2]
local here = __here  ---@diagnostic disable-line: undefined-global
local fmt, max, min, huge = string.format, math.max, math.min, math.huge

local reps, budgets, parts, only, nMatches = 3, { 2, 4, 8 }, { physics = true, session = true }, nil, 2
local i = 1
while i <= #arg do
	local a, v = arg[i], arg[i + 1]
	if a == "--faithful" then i = i - 1
	elseif a == "--reps" then reps = tonumber(v)
	elseif a == "--matches" then nMatches = tonumber(v)
	elseif a == "--budgets" then budgets = {}; for x in v:gmatch("[^,]+") do budgets[#budgets + 1] = tonumber(x) end
	elseif a == "--parts" then parts = {}; for x in v:gmatch("[^,]+") do parts[x] = true end
	elseif a == "--only" then only = {}; for x in v:gmatch("[^,]+") do only[x] = true end
	else error("unknown argument " .. a) end
	i = i + 2
end

import "session/api"
local json = tw.web.json
-- the time of the last call through the door (kubbCall: the call and its answer's
-- encoding, as a client pays for it), without this tool's own decoding of the answer
local lastMs = 0
local function call(m, a)
	local arg = a == nil and "" or json.encode(a)
	local c = __kubbClock
	local t0 = c()
	local text = kubbCall(m, arg)
	lastMs = c() - t0
	local r = json.decode(text)
	if type(r) == "table" and r.error then error(m .. ": " .. r.error) end
	return r
end
call("useTune", { name = "pointer" })
local clock = __kubbClock
local function secClock() return clock() * 0.001 end
local playback, world = tw.playback, tw.world
local frameDt = tw.web.tune.throw.frameDt

print(fmt("slicebench: wasmoon, the pointer tune (physics set %s), %d reps, frameDt 1/%d",
	tw.body.tune.rounded == 1 and "rounded" or (tw.body.tune.realWeights == 1 and "faithful" or "off"), reps,
	math.floor(1 / frameDt + 0.5)))

-- ---------- part 1: the physics ----------
if parts.physics then
	__impactbenchThrows = true
	local saved = arg
	arg = { [0] = here .. "/impactbench.lua" }
	local throws = dofile(here .. "/impactbench.lua")
	arg = saved
	__impactbenchThrows = nil
	print("  throw        | budget | longest slice ms | slices | complete at s | throw s | first hit s | least lead s | slices' ms / whole ms")
	for _, T in ipairs(throws) do
		if not only or only[T[1]] then
			-- the throw whole, as today (playback.finish), for the comparison
			local whole = 0
			for _ = 1, reps do
				local w = T[2]()
				local pb = playback.new(w, frameDt)
				local t0 = clock()
				playback.finish(pb)
				whole = whole + (clock() - t0)
			end
			whole = whole / reps
			local rows = {}
			for _, b in ipairs(budgets) do rows[#rows + 1] = { b, b, "" } end
			for _, b in ipairs(budgets) do rows[#rows + 1] = { b, b / 3, " phone" } end
			for _, row in ipairs(rows) do
				local worst, slicesSum, leadMin, durS, hitT, busy = 0, 0, huge, 0, nil, 0
				for _ = 1, reps do
					local w = T[2]()
					local pb = playback.new(w, frameDt)
					local k, shown = 0, 0
					while not pb.done do
						local t0 = clock()
						playback.advance(pb, row[2] * 0.001, secClock)
						local d = clock() - t0
						busy = busy + d
						k = k + 1
						if d > worst then worst = d end
						-- the picture plays from the release at real time, slowed around the hit as the
						-- clients play it (playback.speed: the hit known once it is computed)
						local lead = pb.frames * frameDt - shown
						if lead < leadMin then leadMin = lead end
						shown = shown + frameDt * playback.speed(shown, w.firstHit and w.firstHit.t or nil)
					end
					slicesSum = slicesSum + k
					durS = pb.frames * frameDt
					hitT = w.firstHit and w.firstHit.t or nil
				end
				local k = slicesSum / reps
				print(fmt("  %-12s | %4.1f%s | %16.2f | %6.0f | %13.2f | %7.2f | %11s | %12.2f | %7.1f / %.1f",
					T[1], row[1], row[3] ~= "" and "ph" or "  ", worst, k, k * frameDt, durS,
					hitT and fmt("%.2f", hitT) or "-", leadMin, busy / reps, whole))
			end
		end
	end
end

-- ---------- part 2: the session ----------
if parts.session then
	local START = { year = 2026, month = 11, day = 28, hour = 12, min = 0 }
	local function matches()
		local out = {}
		for m = 1, nMatches do
			out[m] = { mode = "match", cpu = "both", seed = 4000 + m, surface = ({ "grass", "sand", "snow" })[(m - 1) % 3 + 1],
				wind = "off", first = (m % 2 == 1) and "A" or "B", start = START, maxTurns = 4 }
		end
		return out
	end
	-- one pass: every throw of the matches, sliced with budget b (nil: unsliced). Returns
	-- per throw { ms (the throw's calls together), worst (its longest call) }, the hashes,
	-- and every call's time (the release and each advance)
	local function pass(b)
		local throwsOut, hashes, calls = {}, {}, {}
		for _, o in ipairs(matches()) do
			call("new", o)
			for _ = 1, 400000 do
				local need = call("need")
				if need.kind == "over" then break end
				if need.kind == "throw" then
					local sl = b and (b == "one" and { steps = 1 } or { budgetMs = b }) or nil
					local f = call("frame", { dt = 0.1, speed = 8, slice = sl })
					local d = lastMs
					if f.action then
						calls[#calls + 1] = d
						local total, worst = d, d
						while f.inFlight do
							f = call("advance", sl)
							d = lastMs
							calls[#calls + 1] = d
							total = total + d
							if d > worst then worst = d end
						end
						throwsOut[#throwsOut + 1] = { ms = total, worst = worst }
						hashes[#hashes + 1] = call("hash").hash
					end
				else
					call("apply", { type = need.kind == "punish" and "punish" or "raise", x = need.cursor and need.cursor.x,
						y = need.cursor and need.cursor.y })
				end
			end
		end
		return throwsOut, hashes, calls
	end
	local function sum(t, k) local s = 0; for _, x in ipairs(t) do s = s + x[k] end; return s end
	local function maxOf(t, k) local s = 0; for _, x in ipairs(t) do if x[k] > s then s = x[k] end end; return s end
	local function pct(xs, p)
		table.sort(xs)
		return xs[math.max(1, math.ceil(#xs * p))] or 0
	end
	local base, h0 = nil, nil
	for _ = 1, reps do
		local t, h = pass(nil)
		if not base or sum(t, "ms") < sum(base, "ms") then base = t end
		h0 = h
	end
	local wholes = {}
	for j, x in ipairs(base) do wholes[j] = x.ms end
	print(fmt("  session: %d throws of %d computer matches; unsliced, the release call: median %.1f ms, worst %.1f ms, %.0f ms in all",
		#base, nMatches, pct(wholes, 0.5), maxOf(base, "ms"), sum(base, "ms")))
	print("  budget | calls: median ms | 99th ms | longest ms | over budget + 2 ms | calls' time against unsliced | same hashes")
	local list = { "one" }
	for _, b in ipairs(budgets) do list[#list + 1] = b end
	for _, b in ipairs(list) do
		local best, same, all = nil, true, {}
		for _ = 1, reps do
			local t, h, calls = pass(b)
			for _, d in ipairs(calls) do all[#all + 1] = d end
			for j = 1, #h0 do if h[j] ~= h0[j] then same = false end end
			if #h ~= #h0 then same = false end
			if not best or sum(t, "ms") < sum(best, "ms") then best = t end
		end
		local over = 0
		for _, d in ipairs(all) do if b ~= "one" and d > b + 2 then over = over + 1 end end
		print(fmt("  %6s | %16.2f | %7.2f | %10.2f | %8d of %-6d | %+28.1f%% | %s", b, pct(all, 0.5), pct(all, 0.99),
			pct(all, 1), over, #all, (sum(best, "ms") / sum(base, "ms") - 1) * 100, same and "yes" or "NO"))
		if b == "one" then
			local n = 0
			for _ in ipairs(all) do n = n + 1 end
			print(fmt("         (one step a slice: %.1f us a slice of bookkeeping over the unsliced throw, %d slices)",
				(sum(best, "ms") - sum(base, "ms")) * 1000 / (n / reps), n // reps))
		end
	end
end
