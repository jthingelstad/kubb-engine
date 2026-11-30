import "core/armdynamics"

test("coupled arm torques do the work measured on the three moving links", function()
	local arm = tw.armDynamics
	local U, F, mass, lever, wood, hand, g = 0.30,0.32,0.28,0.065,0.0021,0.0019,9.81
	local m = arm.mechanics(U,F,mass,lever,wood,hand,g)
	local t = arm.tune
	local function energy(s,e,p,vs,ve,vp)
		-- Compute the three independent COM heights and velocities directly.
		local function link(length, angle, rate)
			return -length*math.cos(angle), length*math.cos(angle)*rate, length*math.sin(angle)*rate
		end
		local us, uvy, uvz = link(U,s,vs)
		local fz, fvy, fvz = link(F,e,ve)
		local z1, y1, v1 = link(t.upperCM,s,vs)
		local z2, y2, v2 = link(t.foreCM,e,ve)
		local z3 = us+fz+lever*math.cos(p)
		local y3, v3 = uvy+fvy+lever*math.cos(p)*vp, uvz+fvz-lever*math.sin(p)*vp
		local potential = g*(t.upperMass*z1+t.foreMass*(us+z2)+mass*z3)
		local motion = t.upperMass*(y1*y1+v1*v1) + t.foreMass*((uvy+y2)^2+(uvz+v2)^2) + mass*(y3*y3+v3*v3)
		return potential+0.5*(motion+t.upperInertia*vs^2+t.foreInertia*ve^2+(wood+hand)*vp^2)
	end
	for i = 1, 32 do
		local s, e, p = math.sin(i), math.cos(i), i/5
		local vs, ve, vp = i/2, -i/3, i/7
		local desiredS, desiredE, wrist = 32*i*math.sin(i), 25*i*math.cos(i), 1.4*math.cos(i/4)
		-- Vary the executed moments in half the trials. The contact-free
		-- system must receive exactly the work of those actual torques.
		m.shoulderGain = i%2 == 0 and 0.96 or nil
		m.elbowGain = i%2 == 0 and 1.02 or nil
		local as, ae, ap, requestedS, requestedE = arm.accelerations(m,s,e,p,vs,ve,vp,desiredS,desiredE,wrist)
		local ts = math.max(-t.shoulderExtend,math.min(t.shoulderFlex,requestedS*(m.shoulderGain or 1)))
		local te = math.max(-t.elbowExtend,math.min(t.elbowFlex,requestedE*(m.elbowGain or 1)))
		local h = 1e-6
		local before = energy(s-h*vs,e-h*ve,p-h*vp,vs-h*as,ve-h*ae,vp-h*ap)
		local after = energy(s+h*vs,e+h*ve,p+h*vp,vs+h*as,ve+h*ae,vp+h*ap)
		expect.near((after-before)/(2*h),ts*vs+te*(ve-vs)+wrist*(ve+vp),1e-5)
	end
end)

test("the elbow stop transfers an internal impulse and removes only outward hinge motion", function()
	local arm = tw.armDynamics
	local m = arm.mechanics(0.30, 0.32, 0.28, 0.065, 0.0021, 0.0019, 9.81)
	local function momentum(s, e, p, vs, ve, vp)
		local ab = m.ab * math.cos(s-e)
		local ac = m.ac * math.cos(s+p)
		local bc = m.bc * math.cos(e+p)
		local ps = m.a*vs + ab*ve + ac*vp
		local pe = ab*vs + m.b*ve + bc*vp
		local pp = ac*vs + bc*ve + m.c*vp
		return ps+pe, pp, (vs*ps + ve*pe + vp*pp)/2
	end
	for _, edge in ipairs({arm.tune.minFlex, arm.tune.maxFlex}) do
		-- s=0 puts the hinge exactly at the endpoint, avoiding roundoff in e-s.
		local sign = edge == arm.tune.minFlex and -1 or 1
		local s, e, p = 0, edge, 0.7
		local vs, ve, vp = 3, 3+sign*5, -4
		local beforeArm, beforeTip, beforeEnergy = momentum(s,e,p,vs,ve,vp)
		local ns, ne, np, ws, we, wp, stopped = arm.elbowStop(m,s,e,p,vs,ve,vp)
		expect.truthy(stopped)
		expect.near(ne-ns,edge,1e-12)
		expect.near(we-ws,0,1e-12)
		local afterArm, afterTip, afterEnergy = momentum(ns,ne,np,ws,we,wp)
		expect.near(afterArm,beforeArm,1e-12)
		expect.near(afterTip,beforeTip,1e-12)
		expect.truthy(afterEnergy < beforeEnergy)
		local _, _, _, inwardS, inwardE, inwardP = arm.elbowStop(m,s,e,p,vs,3-sign*5,vp)
		expect.eq(inwardS,vs)
		expect.eq(inwardE,3-sign*5)
		expect.eq(inwardP,vp)
	end
end)

test("the joint controller recovers part of a weak stroke before release", function()
	local arm = tw.armDynamics
	local m = arm.mechanics(.30,.32,.28,.045,.0021,.0019,0)
	m.shoulderGain = .85
	local function motion(u) return u*u,2*u end
	local function distance(time)
		m.followTime = time
		local a = arm.swing(m,motion,.45,.35,.3,.55,1,.15,.7,.06,240)
		-- The prescribed shoulder angle at the end of this stroke is .3 radians.
		return math.abs(a.shoulder-.3)
	end
	local open = distance(0)
	local guided = distance(.06)
	expect.truthy(open > .005)
	expect.truthy(guided < open/2)
end)
