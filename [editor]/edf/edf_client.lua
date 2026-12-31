addEvent ( "hideDummy", true )
addEvent ( "onClientElementPropertyChanged" )

local radiusFuncs = {
	object = getElementRadius,
	building = getElementRadius,
	marker = getMarkerSize,
	ped = getElementRadius,
	vehicle = getElementRadius,
	pickup = function() return 0.5 end
}

local function getRadius ( element )
	local theType = getElementType ( element )
	if ( radiusFuncs[theType] ) then
		return radiusFuncs[theType](element)
	end
	return false
end


--Hide the dummy object
addEventHandler("onClientResourceStart",resourceRoot,
	function()
		for key,object in ipairs(getElementsByType"object") do
			if getElementData ( object, "edf:dummy" ) then
				setObjectScale ( object, 0 )
			end
		end
	end
)

addEventHandler ( "hideDummy",root,
	function()
		setObjectScale ( source, 0 )
	end
)

function edfGetElementScale(element)
	if getElementType(element) == "building" then return false end
	if getElementType(element) == "object" then return (getObjectScale(element)) end
	local target = edfPhysicalElement(element)
	if target and target ~= element then return getElementData(target, "scale") end
	return getElementData(element, "scale") or 1
end

function edfSetElementPosition(element, x, y, z, synchronize)
	if not (x and y and z) then return end
	if isRotatableMarker(element) then return edfMoveMarker(element, x, y, z) end
	local target = edfPhysicalElement(element)
	if target and getElementType(target) == "water" then return edfMoveWater(target, x, y, z) end
	if target then return setElementPosition(target, x, y, z) end
	return edfStoreXYZ(element, "pos", x, y, z, synchronize)
end

function edfSetElementRotation(element, x, y, z, synchronize)
	if not (x and y and z) then return end
	if isRotatableMarker(element) then return edfSetMarkerRotation(element, x, y, z) end
	local kind = getElementType(element)
	if kind == "object" or kind == "building" or kind == "vehicle" or kind == "player" or kind == "ped" then
		exports.editor_main:clearElementQuat(element)
		return setElementRotation(element, x, y, z)
	end
	local handle = edfGetHandle(element)
	if handle then return setElementRotation(handle, x, y, z, getHandleRotationOrder(handle)) end
	return edfStoreXYZ(element, "rot", x, y, z, synchronize)
end

function edfSetElementScale(element, scale)
	if getElementType(element) == "building" then return false end
	if not scale then return end
	if type(scale) == "table" then scale = scale[1] end
	if getElementType(element) == "object" then return setObjectScale(element, scale) end
	local target = edfPhysicalElement(element)
	if target then return setElementData(target, "scale", scale) end
	setElementData(element, "scale", scale)
	return true
end

local function setValue(element, value, setter, key, synchronize)
	if not value then return false end
	local target = edfPhysicalElement(element)
	if target then return setter(target, value) end
	return setElementData(element, key, value, synchronize ~= false)
end

function edfSetElementInterior(element, interior, synchronize)
	return setValue(element, interior, setElementInterior, "interior", synchronize)
end

function edfGetElementDimension(element)
	local target = edfPhysicalElement(element)
	if target then return getElementDimension(target) end
	return getElementData(element, "edf:dimension")
end

function edfGetElementAlpha(element)
	local target = edfPhysicalElement(element)
	if target then return getElementAlpha(target) end
	return getElementData(element, "alpha")
end

function edfSetElementDimension(element, dimension)
	return setValue(element, dimension, setElementDimension, "edf:dimension")
end

function edfSetElementAlpha(element, alpha)
	return setValue(element, alpha, setElementAlpha, "alpha")
end

local function isBasic(element)
	return edfPhysicalElement(element) == element
end

-- Estimate the vertical extent relative to the handle.
function edfGetElementRadius(element, forced)
	if isBasic(element) and (forced or edfGetParent(element) == element) then return getRadius(element) end
	local handle = edfGetHandle(element)
	if not handle then return false end
	local _, _, center = getElementPosition(handle)
	local radius = getRadius(handle) or 0
	for _, child in ipairs(getElementChildren(forced and element or edfGetParent(element))) do
		local _, _, z = getElementPosition(edfPhysicalElement(child) or child)
		radius = math.max(radius, math.abs(z - center) + (edfGetElementRadius(child, true) or 0))
	end
	return radius
end

function edfGetElementBoundingBox(element)
	if isBasic(element) and edfGetParent(element) == element then return getElementBoundingBox(element) end
	local biggest, radius
	for _, child in ipairs(getElementChildren(edfGetParent(element))) do
		local size = getRadius(child) or 0
		if not biggest or size > radius then biggest, radius = child, size end
	end
	if not biggest then return false end
	local a, b, c, d, e, f = getElementBoundingBox(biggest)
	if a then return a, b, c, d, e, f end
	return -radius, -radius, -radius, radius, radius, radius
end

function edfGetElementDistanceToBase(element, forced)
	if isBasic(element) and (forced or edfGetParent(element) == element) then
		return getElementDistanceFromCentreOfMassToBaseOfModel(element)
	end
	local distance = 0
	for _, child in ipairs(getElementChildren(forced and element or edfGetParent(element))) do
		distance = math.max(distance, edfGetElementDistanceToBase(child, true) or 0)
	end
	return distance
end
