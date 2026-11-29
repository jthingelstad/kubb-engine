-- The sliced path proved against the unsliced one (docs/SESSION.md "Sliced throws"): the
-- golden driver's matches (tests/golden/drive.lua) played with every call that computes a
-- throw sliced (frame, apply, applyFrom, cpuPlay, rebuild), each job advanced under an
-- adversarial budget until it completes, and between slices the calls a client may make
-- in flight (on a job's first slice and one in 32 after: showAt at a random time, which must answer the throw so far) and the ones it
-- may not (hash, snapshot, apply, frame: each must be refused, and change nothing). The
-- driver sees the call's answer as the unsliced call gives it. What is compared, action
-- by action: the hash after each action, and a digest of every recording.
--
-- Modes (slices.mode):
--   "ref"     unsliced: the reference this run's digests are compared with
--   "one"     one physics step a slice ({ steps = 1 })
--   "zero"    a zero budget on the host's clock ({ budgetMs = 0 }, and now and then
--             { steps = 0 }): every slice must still make progress
--   "random"  budgets drawn from a fixed seed: { steps = 0..400 } or { budgetMs = 0..6 }
import "core/tw"
import "session/api"
import "session/json"
import "tests/golden/drive"

local json, fnv = tw.web.json, tw.web.session.fnv

local slices = { mode = "ref", digests = {}, slices = 0, probes = 0, jobs = 0, held = 0 }

local real = kubbCall
local SLICED = { frame = true, apply = true, applyFrom = true, cpuPlay = true, rebuild = true }

local seed = 12345
local function rnd(n)
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed % n
end

local function budget()
	local m = slices.mode
	if m == "one" then return { steps = 1 } end
	if m == "zero" then
		if rnd(4) == 0 then return { steps = 0 } end
		return { budgetMs = 0 }
	end
	if rnd(2) == 0 then return { steps = rnd(401) } end
	return { budgetMs = rnd(7) }
end

local function dec(text) return json.decode(text) end

-- Between slices: what a client may ask, and what it may not.
local function probe()
	slices.probes = slices.probes + 1
	local sh = dec(real("showAt", json.encode { t = rnd(1200) / 100 }))
	if sh.error or not (sh.provisional or sh.pending) then
		error("showAt in flight: " .. tostring(sh.error or "not provisional"), 0)
	end
	if sh.held then slices.held = slices.held + 1 end
	if sh.items and sh.computed and sh.t > sh.computed + 1e-9 then error("showAt past what is computed", 0) end
	for _, m in ipairs { "hash", "snapshot", "frame", "setTarget", "togoSeal" } do
		local r = dec(real(m, m == "frame" and '{"dt":0.016}' or (m == "setTarget" and '{"x":0,"y":5}' or "")))
		if type(r) ~= "table" or not (r.error or (r.ok == false and r.inFlight)) then
			error(m .. " was taken in flight", 0)
		end
	end
	local r = dec(real("apply", json.encode { type = "resign" }))
	if not (r.ok == false and r.inFlight) then error("apply was taken in flight", 0) end
	local n = dec(real("need", ""))
	if not n.inFlight then error("need does not say it is in flight", 0) end
end

local function digest(method, r)
	if type(r) ~= "table" then return end
	local d = slices.digests
	if r.recording then d[#d + 1] = method .. " " .. fnv(json.encode(r.recording)) end
	if method == "cpuPlay" and r.steps then
		for _, st in ipairs(r.steps) do d[#d + 1] = "cpuPlay " .. st.h end
	end
	if method == "rebuild" then d[#d + 1] = "rebuild " .. tostring(r.hash) .. " " .. tostring(r.applied) end
end

function kubbCall(method, arg)
	if not SLICED[method] then return real(method, arg) end
	if slices.mode == "ref" then
		local text = real(method, arg)
		digest(method, dec(text))
		return text
	end
	local a = (arg and arg ~= "") and dec(arg) or {}
	local sent
	if method == "apply" then sent = { a = a, slice = budget() } else a.slice = budget(); sent = a end
	local r = dec(real(method, json.encode(sent)))
	if r.error then return json.encode(r) end
	local head = r
	if r.inFlight then slices.jobs = slices.jobs + 1 end
	local first = true
	while r.inFlight do
		-- the probes on a job's first slice and on one slice in 32 after it
		if first or rnd(32) == 0 then probe() end
		first = false
		r = dec(real("advance", json.encode(budget())))
		if r.error then return json.encode(r) end
		slices.slices = slices.slices + 1
	end
	for k, v in pairs(head) do if r[k] == nil then r[k] = v end end
	r.inFlight, r.flight = nil, nil
	digest(method, r)
	return json.encode(r)
end

-- Play the golden matches whose names are in `names` (all when nil) in this mode: per
-- match { name, start, hashes, digests }.
function slices.play(mode, names)
	slices.mode = mode
	local want = nil
	if names then
		want = {}
		for _, n in ipairs(names) do want[n] = true end
	end
	local out = {}
	for _, m in ipairs(tw.golden.matches()) do
		if (not want or want[m.name]) and not m.record then
			slices.digests = {}
			local res = tw.golden.play(m)
			local hs = {}
			for i, a in ipairs(res.actions) do hs[i] = a.type .. " " .. a.hash end
			out[#out + 1] = { name = m.name, start = res.start, hashes = hs, digests = slices.digests }
		end
	end
	return out
end

tw.slices = slices
