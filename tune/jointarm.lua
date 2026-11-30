-- Experimental host tune for offline matches using the three-link arm.
-- The touch and dial use the ordinary pointer tune underneath. Hold the
-- choice fixed for actor, verifier, and replay, as for any session tune.
import "tune/pointer"

local pointer = tw.tune.pointer
local jointarm = { dial = pointer.dial, throw = pointer.throw }

function jointarm.apply()
	pointer.apply()
	local p, a, w = tw.plan.tune, tw.autothrow.tune, tw.world.tune
	p.armR, p.upperArmM, p.elbowFlexDeg, p.elbowRateRatio = .62, .30, 15, -.3
	p.batonLever, p.drillGripRollDeg = .045, 6
	p.wristDynamics, p.strokeDrive, p.armHabit, p.armBowl, p.armDrill = 1, 1, 1, 1, 1
	p.jointDrive, p.jointAim, p.jointInkast, p.jointDrillAim = 1, 1, 1, 1
	p.jointBackDeg, p.jointPace, p.jointFollowTime = 65, 1, .06
	w.drillGripEnd, w.drillGripSide = 1, .25
	a.armCant, a.armWrist, a.jointControl = 1, 1, 1
	a.jointDrillPace, a.jointDrillTorque = 1, 1
	a.inkast.club.grassArc = 105
	a.jointBatonPace = 1
	a.jointBatonSpread = { kid = .48, beginner = .48, club = .40, pro = .28 }
	a.jointBatonHeading = { kid = 1.5, beginner = 1.7, club = 1.54, pro = 2.5 }
	a.jointBatonSignal = { kid = 2, beginner = 2, club = 0, pro = 0 }
	for _,level in ipairs({"kid","beginner","club","pro"}) do a.arm[level] = 1 end
end

tw.tune.jointarm = jointarm
