-- Direct pressure–displacement control from Crum, Wolff and Becker (1999),
-- Fig. 6. Gravity and the instrument integration live in turfinstrument.lua.
-- A compactable surface mat supplies the first 0.20 in of the measured curve.
-- The empirical virgin and reload paths include the rooting soil as well.
local inch, psi = .0254, 6894.757293
local envelope = {
	{0,0}, {.05,2}, {.10,2.8}, {.15,4.7}, {.20,8.3}, {.28,17},
	{.37,40}, {.47,60}, {.57,80}, {.68,95}, {.77,108}
}
-- The first pair is documented in the report. The others are read at the
-- low-pressure ends of Fig. 6, to approximately ±0.01 inch.
local residual = {{0,0},{.28,.20},{.37,.30},{.47,.38},{.77,.59}}
local function curve(points, x)
	for i=2,#points do
		local b,a=points[i],points[i-1]
		if x<=b[1] or i==#points then
			local t=(x-a[1])/(b[1]-a[1])
			return a[2]+t*(b[2]-a[2])
		end
	end
end

local function profile(radius, flat, spread, exponent)
	exponent=exponent or 2
	assert(exponent>=1)
	local n = flat and 1 or 32
	local rings, step = {}, math.pi*radius^2/n
	local ratio = spread and (2*radius)/(2*math.sqrt(3/math.pi)*inch) or 1
	local function referenceDepth(d)
		d=d/inch
		return math.min(.20,d)+math.max(0,d-.20)/ratio
	end
	local function localDepth(reference)
		return inch*(math.min(.20,reference)+math.max(0,reference-.20)*ratio)
	end
	for i=1,n do
		local r2=radius*radius*(i-.5)/n
		rings[i]={offset=flat and 0 or .5-math.sqrt(.25-r2),max=0,pressure=0,permanent=0}
	end
	local maxSet, maxReference=0,0
	local function force(d, speed, commit)
		local total=0
		for _,ring in ipairs(rings) do
			local x=math.max(0,referenceDepth(d-ring.offset))
			local p
			if x>=ring.max then
				p=curve(envelope,x)
				if commit then
					ring.max,ring.pressure,ring.permanent=x,p,curve(residual,x)
					maxSet=math.max(maxSet,localDepth(ring.permanent))
					maxReference=math.max(maxReference,x)
				end
			elseif x<=ring.permanent then
				p=0
			else
				-- Quadratic through the observed unloaded intercept and the peak.
				-- Retracing this branch bounds the effect of missing repeat losses.
				local t=(x-ring.permanent)/(ring.max-ring.permanent)
				p=ring.pressure*t^exponent
			end
			total=total+step*psi*p
		end
		return total
	end
	return force,function() return maxSet,maxReference>.77,maxReference*25.4 end
end

return profile, {envelope=envelope, residual=residual, interpolate=curve, inch=inch, psi=psi}
