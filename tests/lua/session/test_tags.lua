-- Tags (3.0.2, docs/NAMES.md section 14): core/tags, names.tag and names.tagRules.
import "session/api"
import "session/json"
import "core/tags"
local json, T = tw.web.json, tw.tags

local function call(method, a)
	local out = json.decode(_G.kubbCall(method, a and json.encode(a) or ""), true)
	if type(out) == "table" and out.error then error(method .. ": " .. out.error, 2) end
	return out
end

test("tags: the form", function()
	expect.eq(T.check("#K7QM3RXT"), "#K7QM3RXT")
	expect.eq(T.check("K7QM3RXT"), "#K7QM3RXT", "without the #")
	expect.eq(T.check("#k7qm3rxt"), "#K7QM3RXT", "lower case")
	expect.eq(T.check("k7Qm3rXt"), "#K7QM3RXT")
	expect.eq(T.check("#23456789"), "#23456789")
	expect.eq(T.check("#ZZZZZZZZ"), "#ZZZZZZZZ")
	for _, bad in ipairs {
		"", "#", "#K7QM3RX", "K7QM3RXTT", "#K7QM3RX0", "#K7QM3RX1", "#K7QM3RXI", "#K7QM3RXL",
		"#K7QM3RXO", "#K7QM3RXU", "#k7qm3rxi", "#k7qm3rxo", "##K7QM3RX", " K7QM3RXT", "K7QM3RXT ",
		"#K7QM-RXT", "#K7QM3RXÉ", "#К7QM3RXT", -- a Cyrillic К
	} do
		expect.eq(T.check(bad), nil, bad)
	end
	expect.eq(T.check(nil), nil)
	expect.eq(T.check(12345678), nil, "a number is not a tag")
end)

test("tags: the alphabet", function()
	expect.eq(#T.ALPHABET, 30)
	expect.eq(T.LENGTH, 8)
	for c in ("01ILOU"):gmatch(".") do expect.eq(T.ALPHABET:find(c, 1, true), nil, c) end
	for i = 1, #T.ALPHABET do
		local c = T.ALPHABET:sub(i, i)
		expect.eq(T.check(c:rep(8)), "#" .. c:rep(8), c)
	end
end)

test("names.tag and names.tagRules", function()
	local r = call("names.tag", { text = "k7qm3rxt" })
	expect.eq(r.ok, true); expect.eq(r.tag, "#K7QM3RXT")
	r = call("names.tag", { text = "#K7QM3RXO" })
	expect.eq(r.ok, false); expect.eq(r.tag, json.null)
	r = call("names.tag", {})
	expect.eq(r.ok, false); expect.eq(r.tag, json.null)
	local rules = call("names.tagRules", {})
	expect.eq(rules.prefix, "#")
	expect.eq(rules.alphabet, "23456789ABCDEFGHJKMNPQRSTVWXYZ")
	expect.eq(rules.length, 8)
end)
