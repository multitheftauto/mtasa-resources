function edfIsRepresentation(element)
	return getElementData(element, "edf:rep")
end

function edfSetCreatorResource(element, creator)
	return setElementData(element, "edf:creatorResource", getResourceName(creator))
end

function edfGetCreatorClient(element)
	return getElementData(element, "edf:creatorClient")
end

function edfSetCreatorClient(element, creator)
	return setElementData(element, "edf:creatorClient", creator)
end

local function changed(ancestor, property, success)
	if not success then return false end
	triggerEvent("onElementPropertyChanged", ancestor, property)
	return true
end

function edfSetElementPosition(element, x, y, z)
	local ancestor = edfGetAncestor(element) or element
	setElementData(ancestor, "position", {x, y, z})
	if isRotatableMarker(element) then
		return changed(ancestor, "position", edfMoveMarker(element, x, y, z))
	end
	local target = edfPhysicalElement(element)
	if target and getElementType(target) == "water" then
		return changed(ancestor, "position", edfMoveWater(target, x, y, z))
	end
	if target and getElementType(target) == "radararea" then
		return changed(ancestor, "position", edfMoveRadarArea(target, x, y))
	end
	if target then return changed(ancestor, "position", setElementPosition(target, x, y, z)) end
	return changed(ancestor, "position", edfStoreXYZ(element, "pos", x, y, z))
end

function edfSetElementRotation(element, x, y, z, order)
	local ancestor = edfGetAncestor(element) or element
	if isRotatableMarker(element) then
		return changed(ancestor, "rotation", edfSetMarkerRotation(element, x, y, z))
	end
	setElementData(ancestor, "rotation", {x, y, z, order})
	local kind = getElementType(element)
	if kind == "object" or kind == "building" or kind == "vehicle" then
		if not (x and y and z) then return false end
	elseif kind == "player" or kind == "ped" then
		x, y = 0, 0
	else
		local handle = edfGetHandle(element)
		if not handle then return changed(ancestor, "rotation", edfStoreXYZ(element, "rot", x, y, z)) end
		if not order or order == "default" then order = getHandleRotationOrder(handle) end
		element = handle
	end
	return changed(ancestor, "rotation", setElementRotation(element, x, y, z, order))
end

function edfGetElementScale(element)
	if getElementType(element) == "building" then return false end
	if getElementType(element) == "object" then return getObjectScale(element) or 1 end
	local handle = edfGetHandle(element)
	if handle then return getObjectScale(handle) or false end
	return tonumber(getElementData(element, "scale")) or false
end

function edfSetElementScale(element, scale)
	if getElementType(element) == "building" then return false end
	local ancestor = edfGetAncestor(element) or element
	if type(scale) == "table" then scale = scale[1] end
	local target = getElementType(element) == "object" and element or edfGetHandle(element)
	if target then
		if not setObjectScale(target, scale) then return false end
	else
		setElementData(element, "scale", scale or 1)
	end
	setElementData(ancestor, "scale", scale)
	return changed(ancestor, "scale", true)
end

function edfGetElementDimension(element)
	return getElementDimension(element) or tonumber(getElementData(element, "edf:dimension")) or 0
end

function edfGetElementAlpha(element)
	return getElementAlpha(element) or tonumber(getElementData(element, "alpha")) or 255
end

local function setRepresentationValue(element, setter, value)
	if not setter(element, value) then return false end
	for _, child in ipairs(getElementChildren(element)) do
		if edfGetParent(child) == element then setRepresentationValue(child, setter, value) end
	end
	return true
end

function edfSetElementInterior(element, interior)
	return setRepresentationValue(element, setElementInterior, interior)
end

function edfSetElementDimension(element, dimension)
	return setRepresentationValue(element, setElementDimension, dimension)
end

function edfSetElementAlpha(element, alpha)
	return setRepresentationValue(element, setElementAlpha, alpha)
end
