-- The live check on honest play, and what it costs (1.5.0; docs/SESSION.md "A shared match
-- you do not have to trust"). A measuring tool: nothing in the engine changes.
--
--   lua5.4 tools/trustcheck.lua [--parts golden,hand] [--matches 4] [--hands 2,1,0.5] [--seed 1]
--     [--golden n] (the golden part plays only the corpus's first n simulated matches)
--
--   golden  every match of the golden corpus (tests/golden/drive.lua) played natively, each
--           throw and baton to go held to check.throw / check.togo just before it is applied
--           (the person's on the dial held to it, the computer's made again and compared). The
--           driver's scripted stand-ins for a person (m13's short batons, built from the plan,
--           not swung) are counted apart: no dial made them
--   hand    matches of a person against the club computer, the person's every throw a swing
--           drawn from the Gym's recorded hand (tools/gym/human-model.json, its misses scaled
--           x2, x1 and x0.5: human.scale), launched as the session launches a person's swing
--           (throw.playerLaunch) and held to check.throw
-- Prints the actions checked, any the check refused (it must refuse none), and the check's
-- cost per action in desktop ms (mean, median, 95th percentile, most), by kind. Desktop Lua:
-- a phone or a browser's WebAssembly is slower by a factor to measure there.
--
-- As a module (tests/lua/session/test_honest.lua): local tc = dofile("tools/trustcheck.lua"),
-- then tc.hand { matches, hands, seed } and tc.install(record) / tc.uninstall().
local here = (arg and arg[0] or ""):match("^(.*)/[^/]*$") or "."
local asTool = arg and arg[0] and arg[0]:match("trustcheck%.lua$") ~= nil
if asTool then
	local root = here .. "/.."
	local imported = {}
	function import(name)
		name = name:gsub("%.lua$", "")
		if imported[name] then return nil end
		imported[name] = true
		return assert(loadfile(root .. "/" .. name .. ".lua"))()
	end
end
import "session/api"
import "session/check"
import "core/autothrow"
import "core/throwplan"
local session, check, json, throw = tw.web.session, tw.web.check, tw.web.json, tw.web.throw
local autothrow, plan = tw.autothrow, tw.plan
local clock = os.clock

local tc = {}

-- ---------- watching every action applied ----------

local orig
-- record(kind, ms, result, action, session): called before each throw and baton to go is
-- applied, with the check's result. kind: "cpu", "person", "togo" or "scripted" (not checked).
function tc.install(record)
	local S = session.Session
	orig = orig or { applyThrow = S.applyThrow, applyTogo = S.applyTogo }
	S.applyThrow = function(self, a)
		if self.kind == "match" and type(a) == "table" then
			local cpu = session.cpuThrow(self, self.setup)
			if not cpu and a.scripted then
				record("scripted", 0, { ok = true }, a, self)
			else
				local t0 = clock()
				local r = check.throw(self, a)
				record(cpu and "cpu" or "person", (clock() - t0) * 1000, r, a, self)
			end
		end
		return orig.applyThrow(self, a)
	end
	S.applyTogo = function(self, a, revealed)
		if self.kind == "match" and self.phase == "togo" and type(a) == "table" and self.togo
			and not self.togo.acts[a.side] and not self:togoCpu(a.side) then
			if a.scripted then
				record("scripted", 0, { ok = true }, a, self)
			else
				local t0 = clock()
				local r = check.togo(self, a)
				record("togo", (clock() - t0) * 1000, r, a, self)
			end
		end
		return orig.applyTogo(self, a, revealed)
	end
end

function tc.uninstall()
	if not orig then return end
	session.Session.applyThrow, session.Session.applyTogo = orig.applyThrow, orig.applyTogo
end

-- ---------- the recorded hand ----------

local human
local function loadHuman()
	if human then return human end
	tw.human = nil
	local root = (asTool and (here .. "/..")) or "."
	human = dofile(root .. "/tools/gym/human.lua")
	human.model = human.load(root .. "/tools/gym/human-model.json")
	return human
end

-- One person's throw from the recorded hand at scale k on session s (a person's throw set
-- up): the computer's choice of target and stance (thrown clean), the session's plan for
-- it, a swing drawn from the model, the session's own launch. Returns the action.
local function handAction(s, r, k)
	local h = loadHuman()
	local setup = s.setup
	local a0 = autothrow.choose(setup, r, 0)
	local P = a0.plan
	local kubb = setup.projectile == "kubb"
	if kubb then
		s:setTarget(P.tx, P.ty, false)
	else
		s:setTarget(P.tx, P.ty, true)
		s:setStance(P.px, P.py)
	end
	local ts = s.ts
	if ts.planDirty or not ts.sol then throw.replan(ts) end
	local part = h.part(h.model, "club", kubb and "drill" or "baton")
	local sw = h.scale(h.swing(ts.sol, part, r, {}), ts.sol, k)
	local L, how = throw.playerLaunch(ts, sw)
	local a = s:throwAction(L, how, { input = "pointer", back = sw.back, stop = sw.releaseAngle, verdicts = L })
	return json.decode(json.encode(a))
end

-- Matches of a person (Team A) against the club computer, every person's throw from the
-- recorded hand at each scale in o.hands. Returns { checked, refused = [{ why, scale, seq }],
-- ms = [..] }.
function tc.hand(o)
	o = o or {}
	local out = { checked = 0, refused = {}, ms = {} }
	for _, k in ipairs(o.hands or { 2, 1, 0.5 }) do
		for m = 1, o.matches or 4 do
			local seed = (o.seed or 1) * 100 + m
			local s = session.new { mode = "match", cpu = "B", seed = seed, maxTurns = o.maxTurns or 8, raising = "auto",
				start = { year = 2026, month = 11, day = 28, hour = 9, min = 0 },
				teams = { A = { name = "Hands", players = { { name = "Kim" } } } } }
			local r = autothrow.rng(seed * 7919 + 11)
			for _ = 1, 2000 do
				local n = s:need()
				if n.kind == "over" then break end
				if n.kind == "throw" and n.cpu then
					s:applyThrow(s:cpuAction())
				elseif n.kind == "throw" then
					local a = handAction(s, r, k)
					local t0 = clock()
					local res = check.throw(s, a)
					out.ms[#out.ms + 1] = (clock() - t0) * 1000
					out.checked = out.checked + 1
					if not res.ok then out.refused[#out.refused + 1] = { why = res.why, scale = k, seq = a.seq, seed = seed } end
					s:apply(a)
				elseif n.kind == "punish" then
					s:apply { type = "punish", x = n.cursor.x, y = n.cursor.y }
				else
					s:apply { type = "raise" }
				end
			end
		end
	end
	return out
end

-- ---------- figures ----------

function tc.stats(ms)
	local t = {}
	for i, v in ipairs(ms) do t[i] = v end
	table.sort(t)
	local n, sum = #t, 0
	for _, v in ipairs(t) do sum = sum + v end
	if n == 0 then return { n = 0 } end
	local function q(p) return t[math.max(1, math.min(n, math.ceil(p * n)))] end
	return { n = n, mean = sum / n, median = q(0.5), p95 = q(0.95), max = t[n] }
end

local function line(name, st)
	if st.n == 0 then return string.format("  %-9s none", name) end
	return string.format("  %-9s %5d checked  mean %7.2f ms  median %7.2f  p95 %7.2f  max %7.2f", name, st.n, st.mean,
		st.median, st.p95, st.max)
end

local function main()
	local parts, matches, hands, seed, goldenN = { golden = true, hand = true }, 4, { 2, 1, 0.5 }, 1, math.huge
	local i = 1
	while i <= #arg do
		local a, v = arg[i], arg[i + 1]
		if a == "--parts" then
			parts = {}
			for p in v:gmatch("[^,]+") do parts[p] = true end
			i = i + 1
		elseif a == "--matches" then matches = tonumber(v); i = i + 1
		elseif a == "--hands" then
			hands = {}
			for p in v:gmatch("[^,]+") do hands[#hands + 1] = tonumber(p) end
			i = i + 1
		elseif a == "--seed" then seed = tonumber(v); i = i + 1
		elseif a == "--golden" then goldenN = tonumber(v); i = i + 1
		else error("unknown argument " .. a) end
		i = i + 1
	end
	session.useTune("pointer")
	local bad = 0
	if parts.golden then
		import "tests/golden/drive"
		local by = { cpu = {}, person = {}, togo = {}, scripted = {} }
		local refused = {}
		tc.install(function(kind, ms, r, a)
			by[kind][#by[kind] + 1] = ms
			if not r.ok then refused[#refused + 1] = kind .. " " .. tostring(a.seq or a.side) .. ": " .. tostring(r.why) end
		end)
		local t0 = clock()
		local played = 0
		for _, m in ipairs(tw.golden.matches()) do
			if not m.record and played < goldenN then tw.golden.play(m); played = played + 1 end
		end
		tc.uninstall()
		print(string.format("golden corpus, natively (%.0f s with the checks)", clock() - t0))
		for _, k in ipairs { "cpu", "person", "togo" } do print(line(k, tc.stats(by[k]))) end
		print(string.format("  scripted  %5d stand-ins for a person (no dial made them): not checked", #by.scripted))
		print(string.format("  refused   %d", #refused))
		for _, w in ipairs(refused) do print("    " .. w) end
		bad = bad + #refused
	end
	if parts.hand then
		local r = tc.hand { matches = matches, hands = hands, seed = seed }
		print(string.format("the recorded hand x%s, %d matches each against the club computer",
			table.concat((function() local t = {} for j, k in ipairs(hands) do t[j] = tostring(k) end return t end)(), ", x"),
			matches))
		print(line("person", tc.stats(r.ms)))
		print(string.format("  refused   %d", #r.refused))
		for _, w in ipairs(r.refused) do print(string.format("    x%g seed %d seq %d: %s", w.scale, w.seed, w.seq, w.why)) end
		bad = bad + #r.refused
	end
	if bad > 0 then os.exit(1) end
end

if asTool then main() end
return tc
