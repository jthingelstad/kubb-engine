-- Desktop tools import each module once from their chosen engine checkout.
return function(sourceDir)
	local imported = {}
	return function(name)
		if imported[name] then return nil end
		imported[name] = true
		return assert(loadfile(sourceDir .. "/" .. name .. ".lua"))()
	end
end
