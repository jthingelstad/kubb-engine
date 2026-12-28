-- session/json's decoder as it is (1.4.2): pinned, not changed. The session and the pitch
-- read what other players send through it, so what it does with surrogates and with
-- numbers JSON does not allow is fixed here; a change to either is a deliberate one.
import "session/json"
local json = tw.web.json

local function bytes(s) return (s:gsub(".", function(c) return string.format("%02x", c:byte()) end)) end

test("json: a surrogate pair is one character; a lone surrogate is kept as its three bytes", function()
	expect.eq(json.decode('"\\ud83d\\ude42"'), "\u{1F642}", "a pair")
	expect.eq(bytes(json.decode('"\\ud800"')), "eda080", "a lone high surrogate")
	expect.eq(bytes(json.decode('"\\udc00"')), "edb080", "a lone low surrogate")
	expect.eq(bytes(json.decode('"\\ud800\\u0041"')), "eda08041", "a high one before a letter")
	expect.eq(bytes(json.decode('"\\ud800\\ud800"')), "eda080eda080", "two high ones")
	expect.eq(utf8.len(json.decode('"\\ud800"')), nil, "which is not UTF-8")
	expect.eq(pcall(json.decode, '"\\u00"'), false, "a short escape is refused")
end)

test("json: numbers: what it takes beyond JSON and what it refuses", function()
	expect.eq(json.decode("1e999"), math.huge, "1e999 is infinity")
	expect.eq(json.decode("-1e999"), -math.huge, "and -1e999 minus infinity")
	expect.eq(json.encode(math.huge), "1e999", "written back the same")
	expect.eq(math.type(json.decode("01")), "integer", "a leading zero is read")
	expect.eq(json.decode("01"), 1, "as 1")
	expect.eq(math.type(json.decode("1.")), "float", "a bare point is read as a float")
	expect.eq(json.encode(json.decode("-0.0")), "-0.0", "-0.0 kept")
	expect.eq(math.type(json.decode("1e5")), "float", "an exponent makes a float")
	expect.eq(math.type(json.decode("3")), "integer", "3 an integer")
	for _, bad in ipairs { "1e", "-", ".5", "+1", "0x10", "1.5.5", "1-2", "NaN", "Infinity" } do
		expect.eq(pcall(json.decode, bad), false, "refused: " .. bad)
	end
end)

test("JSON strings keep plain spans and escapes, including in keys", function()
	local long = string.rep("Kubb Å ", 1024)
	local v = { [""] = "", [long] = long, ['a"b'] = long .. '\\' .. long .. '\n"x"\0' }
	local d = json.decode(json.encode(v))
	for k, text in pairs(v) do expect.eq(d[k], text) end
	expect.eq(json.decode([["a\tb\/c\\d\u0065"]]), "a\tb/c\\de")
	for _, bad in ipairs { '"abc', '"abc\\', '"abc\\x"', '"abc\\"' } do
		expect.eq(pcall(json.decode, bad), false)
	end
end)

test("json: shorter siblings, nested calls and failed writes leave no stale output", function()
	local child = setmetatable({ x = 2 }, { __pairs = function(t)
		expect.eq(json.encode({ z = 1 }), '{"z":1}')
		return next, t, nil
	end })
	local v = { { b = 2, a = 1 }, child, {}, { 3 }, json.object(), { c = { b = 4 }, a = 0 } }
	expect.eq(json.encode(v), '[{"a":1,"b":2},{"x":2},[],[3],{},{"a":0,"c":{"b":4}}]')
	local ok, err = pcall(json.encode, { a = 1, b = { bad = function() end } })
	expect.eq(ok, false)
	expect.eq(err, "json: a function at .b.bad")
	expect.eq(json.encode({ 1 }), "[1]")
	local large = {}
	for i = 1, 5000 do large[i] = 0 end
	expect.eq(json.encode(large), "[" .. string.rep("0,", 4999) .. "0]")
	expect.eq(json.encode(true), "true")
end)
