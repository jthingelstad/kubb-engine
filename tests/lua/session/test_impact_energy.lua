-- A two-metre throw with the steering tap 10 ms early. In the B frame step 77 used
-- to turn 3 J into 1.37e140 J and leave the baton at NaN. Replay the
-- captured launch directly so changes to the meter cannot mask it.
import "session/api"
local S, W = tw.web.session, tw.world
S.useTune("pointer")

for _, side in ipairs { "A", "B" } do
	test("a two-metre hit through five spaced Kubbs cannot create energy, side " .. side, function()
		local x, y = 1.32, 4.15
		local pieces = {}
		for i = 1, 5 do
			pieces[i] = { id = "k" .. i, kind = "kubb", x = x, y = y + (i - 1) * 0.08 }
		end
		local w = W.new { side = side, surface = "grass", ground = S.groundFor(0, "day", "grass"),
			stakes = false, pieces = pieces }
		W.launchBaton(w, x, y - 2, 0.0043077401241695427, 6.9519660514561252,
			7.0555184869384187, 1.2008663987864099, 0, "baton", 0.25595754650747404, 0, 1.2562211037691156)
		local before = W.energy(w)
		while not W.isAtRest(w) do
			W.step(w)
			local after = W.energy(w)
			expect.truthy(after >= 0 and after <= before + 1e-9,
				string.format("step %d: %.10g J to %.10g J", w.steps, before, after))
			before = after
		end
		expect.eq(W.completion(w), "rest")
		expect.eq(w.firstContact.with, "k1")
		expect.truthy(w.byId.k5.touched, "impact reached the rear Kubb")
	end)
end
