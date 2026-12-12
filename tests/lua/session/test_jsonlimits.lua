import "session/json"
local json = tw.web.json

test("JSON counts discarded nulls and checks bytes before parsing", function()
	local body = string.rep("null,", 999998)
	expect.eq(type(json.decode("[" .. body .. "null]")), "table")
	local ok, why = pcall(json.decode, "[" .. body .. "null,null]")
	expect.eq(ok, false)
	expect.truthy(why:find("too many values"))
	local limit = string.rep(" ", 16 * 1024 * 1024 - 1) .. "1"
	expect.eq(json.decode(limit), 1)
	ok, why = pcall(json.decode, limit .. " ")
	expect.eq(ok, false)
	expect.truthy(why:find("input too large"))
end)
