-- Three planar rigid links. The shoulder and forearm angles point forward
-- from hanging down; the wood's tip points forward from upright. Wrist torque
-- therefore does work on the sum of the forearm and tip angles.
import "core/tw"

local arm = {}
local sin, cos, min, max = math.sin, math.cos, math.min, math.max

-- Segment masses, inertias at the centre, and centre distances are adapted
-- from Zhou et al., Energy Optimal Trajectories in Human Arm Motion (2017),
-- Table 1. Their reference links are 0.30 and 0.32 m. Scale their centres
-- and radii of gyration for the selected geometry. This is a model subject.
-- The limits are the cohort mean isometric flexion/extension moments from
-- Upper-Limb Isometric Force Feasible Set (2021), Table 2. Holding them
-- constant through a fast throw is an experimental assumption.
arm.tune = {
	upperMass = 2, foreMass = 1.5, upperInertia = 0.016, foreInertia = 0.011,
	upperCM = 0.15, foreCM = 0.12,
	-- Representative passive stops, a few degrees beyond the mean active range
	-- (-2 to 146 degrees, PMID 31210794). Individual endpoints vary.
	minFlex = math.rad(-5), maxFlex = math.rad(150),
	shoulderFlex = 71.6, shoulderExtend = 87.5, elbowFlex = 68.1, elbowExtend = 61,
}

function arm.mechanics(U, F, mass, lever, woodInertia, handInertia, g)
	local t = arm.tune
	local su, sf = U/0.30, F/0.32
	local m1, m2 = t.upperMass, t.foreMass
	local c1, c2 = t.upperCM*su, t.foreCM*sf
	return {
		U = U, F = F, lever = lever,
		a = t.upperInertia*su*su + m1*c1*c1 + (m2+mass)*U*U,
		b = t.foreInertia*sf*sf + m2*c2*c2 + mass*F*F,
		c = handInertia + woodInertia + mass*lever*lever,
		ab = U*(m2*c2 + mass*F), ac = mass*U*lever, bc = mass*F*lever,
		gs = g*(m1*c1 + (m2+mass)*U), ge = g*(m2*c2 + mass*F), gp = g*mass*lever,
	}
end

-- Command angular accelerations at shoulder and forearm, subject to the
-- available joint moments. Reactions from the other links and from gravity
-- belong to the same mass matrix. No subsequent adjustment to hand speed.
function arm.accelerations(m, s, e, p, vs, ve, vp, wantS, wantE, wrist)
	local se, sp, ep = s-e, s+p, e+p
	local seSin, spSin, epSin = sin(se), sin(sp), sin(ep)
	local ab, ac, bc = m.ab*cos(se), m.ac*cos(sp), m.bc*cos(ep)
	local fs = -m.gs*sin(s) - m.ab*seSin*ve*ve + m.ac*spSin*vp*vp
	local fe = -m.ge*sin(e) + m.ab*seSin*vs*vs + m.bc*epSin*vp*vp
	local fp = m.gp*sin(p) + m.ac*spSin*vs*vs + m.bc*epSin*ve*ve
	local freeTip = (fp+wrist-ac*wantS-bc*wantE)/m.c
	local elbow = ab*wantS + m.b*wantE + bc*freeTip - fe - wrist
	local shoulder = m.a*wantS + ab*wantE + ac*freeTip - fs + elbow
	local t = arm.tune
	local ts = max(-t.shoulderExtend, min(t.shoulderFlex, shoulder*(m.shoulderGain or 1)))
	local te = max(-t.elbowExtend, min(t.elbowFlex, elbow*(m.elbowGain or 1)))
	if ts == shoulder and te == elbow then return wantS, wantE, freeTip, shoulder, elbow end
	-- Eliminate the unconstrained tip row, then solve the symmetric 2x2
	-- shoulder/forearm system. Joint torque at the elbow reacts at the shoulder.
	local a, b, d = m.a-ac*ac/m.c, ab-ac*bc/m.c, m.b-bc*bc/m.c
	local r1 = fs+ts-te - ac*(fp+wrist)/m.c
	local r2 = fe+te+wrist - bc*(fp+wrist)/m.c
	local det = a*d - b*b
	local as, ae = (d*r1-b*r2)/det, (a*r2-b*r1)/det
	return as, ae, (fp+wrist-ac*as-bc*ae)/m.c, shoulder, elbow
end

-- A frictionless elbow stop reacts equally and oppositely on the two arm
-- links. M^-1 * (-1,1,0) gives the motion of all three links per unit hinge
-- impulse. Remove only outward relative speed, with zero restitution.
local function hingeResponse(m, s, e, p)
	local ac, bc = m.ac*cos(s+p), m.bc*cos(e+p)
	local a = m.a - ac*ac/m.c
	local b = m.ab*cos(s-e) - ac*bc/m.c
	local d = m.b - bc*bc/m.c
	local det = a*d-b*b
	local ds, de = (-d-b)/det, (a+b)/det
	return ds, de, -(ac*ds+bc*de)/m.c
end

function arm.elbowStop(m, s, e, p, vs, ve, vp)
	local angle = e-s
	local low, high = arm.tune.minFlex, arm.tune.maxFlex
	if angle > low and angle < high then return s,e,p,vs,ve,vp,false end
	local stop = angle <= low and low or high
	local ds, de, dp = hingeResponse(m,s,e,p)
	local correction = (stop-angle)/(de-ds)
	s,e,p = s+ds*correction,e+de*correction,p+dp*correction
	local rate = ve-vs
	if (angle <= low and rate < 0) or (angle >= high and rate > 0) then
		ds,de,dp = hingeResponse(m,s,e,p)
		local impulse = -rate/(de-ds)
		vs,ve,vp = vs+ds*impulse,ve+de*impulse,vp+dp*impulse
	end
	return s,e,p,vs,ve,vp,true
end

-- The measured stroke commands the change in shoulder speed over each
-- interval. The elbow technique commands a relative share of this motion.
-- Integrate the two joint reactions and the held wood through that interval.
function arm.swing(m, motion, duration, sweep, shoulderEnd, foreEnd, ratio, neutral, wristK, wristB, steps)
	local s, e, p = shoulderEnd-sweep, foreEnd-ratio*sweep, neutral+ratio*sweep
	local vs, ve, vp = 0, 0, 0
	local rest = neutral+foreEnd
	local dt = duration/steps
	local half, sixth = dt/2, dt/6
	local peakS, peakE, limited, stops, minFlex, maxFlex = 0,0,0,0,e-s,e-s
	local adjustS, adjustE = 0, 0
	local function rates(ss, ee, pp, ws, we, wp, command)
		local wrist = wristK*(rest-ee-pp)-wristB*(we+wp)
		return arm.accelerations(m,ss,ee,pp,ws,we,wp,command+adjustS,ratio*command+adjustE,wrist)
	end
	local position, previous = motion(0)
	for i = 1, steps do
		local nextPosition, speed = motion(i/steps)
		local command = sweep*(speed-previous)/(dt*duration)
		-- A sampled position-and-speed controller follows the intended path.
		-- It requests extra joint acceleration, using the same moment limits as
		-- the drive. Both inputs are joint state, known before the hand opens.
		if m.followTime and m.followTime > 0 then
			local invTime = 1/m.followTime
			local left, targetRate = sweep*(1-position), sweep*previous/duration
			adjustS = invTime*((shoulderEnd-left-s)*invTime+2*(targetRate-vs))
			adjustE = invTime*((foreEnd-ratio*left-e)*invTime+2*(ratio*targetRate-ve))
		end
		position, previous = nextPosition, speed
		local a1,b1,c1 = rates(s,e,p,vs,ve,vp,command)
		local v2,w2,z2 = vs+half*a1, ve+half*b1, vp+half*c1
		local a2,b2,c2,ts,te = rates(s+half*vs,e+half*ve,p+half*vp,v2,w2,z2,command)
		local v3,w3,z3 = vs+half*a2, ve+half*b2, vp+half*c2
		local a3,b3,c3 = rates(s+half*v2,e+half*w2,p+half*z2,v3,w3,z3,command)
		local v4,w4,z4 = vs+dt*a3, ve+dt*b3, vp+dt*c3
		local a4,b4,c4 = rates(s+dt*v3,e+dt*w3,p+dt*z3,v4,w4,z4,command)
		s, e, p = s+sixth*(vs+2*v2+2*v3+v4), e+sixth*(ve+2*w2+2*w3+w4), p+sixth*(vp+2*z2+2*z3+z4)
		vs, ve, vp = vs+sixth*(a1+2*a2+2*a3+a4), ve+sixth*(b1+2*b2+2*b3+b4), vp+sixth*(c1+2*c2+2*c3+c4)
		local atStop
		s,e,p,vs,ve,vp,atStop = arm.elbowStop(m,s,e,p,vs,ve,vp)
		if atStop then stops=stops+1 end
		peakS, peakE = max(peakS,math.abs(ts)), max(peakE,math.abs(te))
		local t = arm.tune
		if ts>t.shoulderFlex or ts < -t.shoulderExtend or te>t.elbowFlex or te < -t.elbowExtend then limited=limited+1 end
		minFlex, maxFlex = min(minFlex,e-s), max(maxFlex,e-s)
	end
	local vy = m.U*cos(s)*vs + m.F*cos(e)*ve
	local vz = m.U*sin(s)*vs + m.F*sin(e)*ve
	return { shoulder=s, forearm=e, tip=p, ws=vs, we=ve, spin=vp, vy=vy, vz=vz,
		y=m.U*sin(s)+m.F*sin(e), z=-m.U*cos(s)-m.F*cos(e),
		peakShoulder=peakS, peakElbow=peakE, limited=limited/steps, stops=stops/steps, minFlex=minFlex, maxFlex=maxFlex }
end

tw.armDynamics = arm
