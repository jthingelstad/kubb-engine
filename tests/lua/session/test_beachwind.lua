import "session/api"
import "session/check"
import "tests/lua/session/helpers"

local session,check = tw.web.session,tw.web.check
session.useTune("pointer")

test("Beach wind blows inland in either thrower's frame and survives independent checking", function()
	local seen = {}
	for _,first in ipairs({"A","B"}) do
		for _,wind in ipairs({"off","light","strong"}) do
			local opts = session.sceneOptions({mode="match",scene="beach",seed=51,first=first,
				cpu="both",wind=wind,start={year=2026,month=11,day=29,hour=12,min=0}})
			local s = session.new(opts)
			local before = s:snapshot()
			local restored = session.restore(before)
			expect.eq(s.ts.windX,restored.ts.windX)
			expect.eq(s.ts.windY,restored.ts.windY)
			local side = s.setup.side
			seen[side]=true
			if wind == "off" then
				expect.eq(s.ts.windX,0); expect.eq(s.ts.windY,0)
				expect.eq(s.windInfo,nil)
			else
				expect.truthy((side=="A" and s.ts.windY<0) or (side=="B" and s.ts.windY>0))
				expect.truthy(math.abs(s.ts.windX/s.ts.windY)<math.tan(math.rad(25)))
				expect.eq(s.windInfo.x,s.ts.windX); expect.eq(s.windInfo.y,s.ts.windY)
			end
			local o = cpuThrow(s)
			expect.truthy(check.throw(restored,o.action).ok)
		end
	end
	expect.truthy(seen.A and seen.B)
end)
