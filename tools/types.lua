-- The engine as types, for the type checker (tools/lint.mjs, `make lint`): loads every engine
-- file and prints a definition file for lua-language-server with one class a table reached
-- from `tw`, its fields, and how many arguments each function takes. Made from the loaded engine, so
-- nothing is annotated by hand and it cannot fall behind the code.
--
--   lua5.4 tools/types.lua <engine file> ... > build/lua-types/tw.lua
local here = arg[0]:match("^(.*)/[^/]*$") or "."
local DEEPEST <const> = 3     -- tables below tw.<module>.<table>.<table> are `any`
local RESULTS <const> = "any" .. (", any"):rep(11)   -- how many a function returns is not known

local imported = {}
function import(name)
	if imported[name] then return nil end
	imported[name] = true
	return assert(loadfile(here .. "/../" .. name .. ".lua"))()
end
for _, f in ipairs(arg) do import((f:gsub("%.lua$", ""))) end

local function isName(k) return type(k) == "string" and k:match("^[%a_][%w_]*$") ~= nil end

-- A table whose keys are all names is a class; a list, a map by other keys, an empty table
-- and one with a metatable are `any`, since what they hold is not known here.
local function isClass(t)
	if next(t) == nil or getmetatable(t) then return false end
	for k in pairs(t) do if not isName(k) then return false end end
	return true
end

local class, depth, order = { [tw] = "tw" }, { [tw] = 0 }, { tw }
local function typeOf(v, path, d)
	if type(v) == "function" then
		local info, params = debug.getinfo(v, "u"), {}
		for i = 1, info.nparams do params[i] = "a" .. i .. "?: any" end
		if info.isvararg then params[#params + 1] = "...: any" end
		return "fun(" .. table.concat(params, ", ") .. "): " .. RESULTS
	elseif type(v) == "table" then
		if not class[v] and d <= DEEPEST and isClass(v) then
			class[v], depth[v], order[#order + 1] = path, d, v
		end
		return class[v] or "any"
	end
	return "any"
end

print("---@meta\n-- Written by tools/types.lua from the loaded engine: do not edit.")
local i = 1
while order[i] do
	local t, keys = order[i], {}
	for k in pairs(t) do keys[#keys + 1] = k end
	table.sort(keys)
	print("\n---@class " .. class[t])
	for _, k in ipairs(keys) do
		print("---@field " .. k .. " " .. typeOf(t[k], class[t] .. "." .. k, depth[t] + 1))
	end
	i = i + 1
end
print("\n---@type tw\ntw = nil")
