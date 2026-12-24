-- Desktop test runner for the engine, on plain Lua 5.4.
--   lua5.4 tests/lua/run.lua [test_file.lua ...]
-- With no arguments it runs every tests/lua/test_*.lua. Exits non-zero if any
-- test fails. No dependencies. TEST_PART=i/n runs every nth test from the ith and names
-- each one: CI's shards split a long file so (tests/ci/shard.mjs PARTS).

local here = arg[0]:match("^(.*)/[^/]*$") or "."
local root = here .. "/../.."
local sourceDir = root

-- The import shim. Playdate's `import "core/vec"` runs core/vec.lua (in the
-- game, source/core/vec.lua) once and returns its value the first time, nil
-- after (Inside Playdate 4.2). This does the same from the repository's root,
-- so core files run unchanged.
local imported = {}
function import(name)
	name = name:gsub("%.lua$", "")
	if name:match("^CoreLibs/") then
		error("import \"" .. name .. "\": CoreLibs is Playdate-only; core/ must stay pure Lua", 2)
	end
	if imported[name] then return nil end
	imported[name] = true
	local chunk, err = loadfile(sourceDir .. "/" .. name .. ".lua")
	if not chunk then error("import \"" .. name .. "\": " .. err, 2) end
	return chunk()
end

-- A tiny assert-based harness.
local tests = {}
function test(name, fn) tests[#tests + 1] = { name = name, fn = fn, file = CURRENT_FILE } end

expect = {}
function expect.eq(actual, expected, what)
	if actual ~= expected then
		error(string.format("%sexpected %s, got %s", what and (what .. ": ") or "",
			tostring(expected), tostring(actual)), 2)
	end
end
function expect.near(actual, expected, tol, what)
	tol = tol or 1e-9
	if type(actual) ~= "number" or math.abs(actual - expected) > tol then
		error(string.format("%sexpected %s +/- %g, got %s", what and (what .. ": ") or "",
			tostring(expected), tol, tostring(actual)), 2)
	end
end
function expect.truthy(v, what)
	if not v then error((what or "expected a true value") .. ", got " .. tostring(v), 2) end
end

-- squareAt(v, fn): fn with the square arrival (plan.squareFor, on from 1.5.0 for club, pro
-- and a person's three meters) set to v (0 or 1) at every level and meter, the computer's
-- own level tables too, and put back after (errors too). For tests that pin the plan as it
-- was before 1.5.0, and the square arrival's own.
function squareAt(v, fn)
	local plan, was = tw.plan, {}
	for _, set in ipairs { plan.levels, plan.meters } do
		for _, lv in pairs(set) do was[lv] = lv.square; lv.square = v end
	end
	if tw.autothrow then
		for _, name in ipairs(plan.LEVELS) do
			local c = tw.autothrow.cpuLevel(name)
			was[c] = c.square; c.square = v
		end
	end
	local ok, err = pcall(fn)
	for lv, w in pairs(was) do lv.square = w end
	if not ok then error(err, 0) end
end

local function listTests()
	local files = {}
	local p = io.popen('ls "' .. here .. '"')
	for f in p:lines() do
		if f:match("^test_.*%.lua$") then files[#files + 1] = here .. "/" .. f end
	end
	p:close()
	table.sort(files)
	return files
end

local files = {}
for i = 1, #arg do files[#files + 1] = arg[i] end
if #files == 0 then files = listTests() end

local loadFailures = 0
for _, f in ipairs(files) do
	CURRENT_FILE = f:match("[^/]*$")
	local chunk, err = loadfile(f)
	local ok = chunk ~= nil
	if ok then ok, err = pcall(chunk) end
	if not ok then
		loadFailures = loadFailures + 1
		print("FAIL " .. CURRENT_FILE .. " (load): " .. tostring(err))
	end
end

local part, parts = (os.getenv("TEST_PART") or "1/1"):match("^(%d+)/(%d+)$")
part, parts = tonumber(part), tonumber(parts)
assert(part and part >= 1 and part <= parts, "TEST_PART is i/n with 1 <= i <= n")
if parts > 1 then
	local mine = {}
	for k = part, #tests, parts do mine[#mine + 1] = tests[k]; print("part " .. part .. "/" .. parts .. ": " .. tests[k].name) end
	assert(#mine > 0, "TEST_PART " .. part .. "/" .. parts .. " has no tests")
	tests = mine
end

local passed, failed = 0, 0
for _, t in ipairs(tests) do
	local ok, err = pcall(t.fn)
	if ok then
		passed = passed + 1
	else
		failed = failed + 1
		print("FAIL " .. t.file .. ": " .. t.name .. "\n     " .. tostring(err))
	end
end
failed = failed + loadFailures
print(string.format("lua: %d passed, %d failed (%d files)", passed, failed, #files))
os.exit(failed == 0 and 0 or 1)
