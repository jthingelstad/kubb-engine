-- physfuzz 33017:154 mutates the launch after the plan. Also exercise
-- a legitimate long throw through the timed input, replay and restore.
import "session/api"
import "session/session"
import "session/check"
tw.web.session.useTune("pointer")
local S,J = tw.web.session,tw.web.json

local function run(side)
	local config = {mode="match",first=side,seed=33017,start={year=2026,month=12,day=17,hour=9,min=0}}
	local s,peer = S.new(config),S.new(config)
	s:setTarget(-2,8)
	s:setArc(135)
	local ts = s.ts
	local back,stop = 179.999,s:aimView().plan.release
	local points = {{phase="down",timed=true,x=0,y=0,t=0},
		{x=0,y=back/600,t=0.3},{x=0,y=back/600,t=0.4}}
	local n = math.ceil((back+stop)/1300*120)
	for i=1,n do
		local a = (back+stop)*i/n
		points[#points+1] = {phase=i==n and "up" or nil,x=0,y=(back-a)/600,t=0.4+a/1300}
	end
	local action = J.decode(J.encode(assert(s:frame{touch=points}.action)))
	expect.truthy(tw.web.check.throw(peer,action).ok)
	expect.truthy(peer:apply(action).ok)
	expect.eq(s:hash(),peer:hash())
	expect.eq(ts.result.firstContact.with,"ground")
	expect.eq(ts.result.completion,"rest")
	local e = tw.debris.pieces(s.m.debris,side)[1]
	expect.truthy(e.kind=="baton" and e.y>20,"exercise the diagnostic boundary")
	local text = s:snapshot()
	expect.eq(tw.web.shape.snapshot(J.decode(text),true),nil)
	local restored = S.restore(text)
	expect.eq(restored:hash(),s:hash())
	local carried = tw.debris.pieces(restored.m.debris,side)[1]
	expect.near(carried.y,e.y,1e-9)
end

test("a valid full-power miss past 20 m settles and survives a strict restore",function()
	local plan,body = tw.plan.tune,tw.body.tune
	local hand,rounded = plan.flatHand,body.rounded
	plan.flatHand,body.rounded = 1,1
	local ok,err = pcall(function() run("A"); run("B") end)
	plan.flatHand,body.rounded = hand,rounded
	if not ok then error(err,0) end
end)
