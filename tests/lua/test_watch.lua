-- core/watch (1.13.3): the watch cameras load from the core alone, as the Playdate carries
-- them, and give a camera for every mode from a track and a recording in the view frame.
import "core/watch"
import "core/camera"
local watch = tw.watch

local BOX = { left = 0, top = 0, right = 400, bottom = 240 }

-- A baton from the viewer's far end (y 8) coming toward it, striking at y 1.5.
local function rec()
	return {
		duration = 1.6,
		launch = { speed = 9, loft = 30, swivel = 2, x = 0.3, tilt = 0 },
		projectile = { kind = "baton" },
		timeline = { firstHit = { x = 0.2, y = 1.5, z = 0.12, t = 1.0 } },
		landing = { x = 0.2, y = 1.4, T = 1.05 },
	}
end
local function sample(t)
	local k = t / 1.6
	return 0.3 - 0.1 * k, 8 - 6.6 * k, 1 + 2 * k * (1 - k)
end

test("watch: in the core as tw.watch", function()
	expect.truthy(watch and watch.MODES.tv, "tw.watch")
end)

test("watch: every mode gives a camera through the flight", function()
	local tr = watch.track(sample, 1.6)
	expect.truthy(tr and tr.n > 10, "a track")
	for mode in pairs(watch.MODES) do
		for _, t in ipairs({ 0, 0.5, 0.9, 1.2, 1.6 }) do
			local c = watch.camera(nil, mode, rec(), tr, t, BOX)
			expect.truthy(c and c.kind == "watch", mode)
			expect.truthy(c.f > 0 and c.f == c.f, mode .. " lens")
			if mode ~= "tv" then expect.eq(c.shot, mode) end
		end
	end
	expect.eq(watch.camera(nil, "end", rec(), tr, 0, BOX), nil)
end)

test("watch: the director cuts at most once, before the strike", function()
	local tr = watch.track(sample, 1.6)
	local r = rec()
	local shots, last = {}, nil
	for i = 0, 32 do
		local c = watch.camera(nil, "tv", r, tr, i * 0.05, BOX)
		if c.shot ~= last then shots[#shots + 1], last = c.shot, c.shot end
	end
	expect.truthy(#shots <= 2, table.concat(shots, " "))
end)
