local freecam = Movement.freecam

-- TO DO
-- stop game physics from making OBJECTS spin and fall
-- make it possible for elements to hit surfaces properly

local SURFACE_ERROR_CORRECTION_OFFSET = .05

local ignoreElementWalls = true -- 'false' not supported yet

local isEnabled = false

local camX, camY, camZ

local selectedElement
local centerToBaseDistance

local rotationless
local rotX, rotY, rotZ
local scale

local collisionless
local minZ

local hasRotation = {
	object = true,
	player = true,
	spawnpoint = true,
	vehicle = true,
	ped = true,
}

-- PRIVATE
local function getMovementRotation(element)
	if exports.edf:isRotatableMarker(element) then
		return exports.edf:edfGetElementRotation(element)
	end
	local elementType = getElementType(element)
	if elementType == "player" or elementType == "ped" then
		return getElementRotation(element)
	elseif elementType == "object" or elementType == "vehicle" then
		return getElementRotation(element, "ZYX")
	end
end

local function getCoordsWithBoundingBox(origX, origY, origZ)
	if (not collisionless) then
		local newX, newY, newZ = origX, origY, origZ
		if (ignoreElementWalls) then
			local surfaceFound, surfaceX, surfaceY, surfaceZ, element = processLineOfSight(origX, origY, origZ + SURFACE_ERROR_CORRECTION_OFFSET, origX, origY, origZ + (minZ or 0), true, true, true, true, true, true, false, true, selectedElement)
			if (surfaceFound) then
				newZ = surfaceZ + centerToBaseDistance
			end
		end
		return newX, newY, newZ
	else
		return false
	end
end

local function rotateWithMouseWheel(key)
	if not isElement(selectedElement) or rotationless or not getCommandState("mod_rotate") then return end
	rotX, rotY, rotZ = Movement.rotateWithMouse(selectedElement, key, rotX, rotY, rotZ)
end

local function onClientRender_freecam()
	if not selectedElement or not isElement(selectedElement) then
		selectedElement = nil
		return
	end

	local targetX, targetY, targetZ
	camX, camY, camZ, targetX, targetY, targetZ = getCameraMatrix()

	-- alter the vector length to fit the maximum distance
	local distance = getDistanceBetweenPoints3D ( camX, camY, camZ, targetX, targetY, targetZ )
	targetX = camX + ((targetX - camX)/distance) * Movement.maxDistance
	targetY = camY + ((targetY - camY)/distance) * Movement.maxDistance
	targetZ = camZ + ((targetZ - camZ)/distance) * Movement.maxDistance

	-- process line, checking for water and surfaces
	local surfaceFound, surfaceX, surfaceY, surfaceZ, element = processLineOfSight(camX, camY, camZ, targetX, targetY, targetZ, true, true, true, true, true, true, false, true, selectedElement)
	local waterFound, waterX, waterY, waterZ = testLineAgainstWater(camX, camY, camZ, targetX, targetY, targetZ)

	-- raise height if pickup or a marker
	if (getElementType(selectedElement) == "pickup") or (getElementType(selectedElement) == "marker") then
		if (surfaceFound) then
			surfaceZ = surfaceZ + 1
		end
		if (waterFound) then
			waterZ = waterZ + 1
		end
	end

	-- check if water or surface was found
	if (surfaceFound and waterFound) then
		-- if both found, compare distances
		local waterDistanceSquared = (waterX - camX)^2 + (waterY - camY)^2 + (waterZ - camZ)^2
		local surfaceDistanceSquared = (surfaceX - camX)^2 + (surfaceY - camY)^2 + (surfaceZ - camZ)^2
		if (waterDistanceSquared >= surfaceDistanceSquared) then
			if (not collisionless) then
				local finalX, finalY, finalZ = getCoordsWithBoundingBox(surfaceX, surfaceY, surfaceZ)
				Movement.setPosition(selectedElement, finalX, finalY, finalZ)
			else
				Movement.setPosition(selectedElement, surfaceX, surfaceY, surfaceZ)
			end
		else
			if (not collisionless) then
				local finalX, finalY, finalZ = getCoordsWithBoundingBox(waterX, waterY, waterZ)
				Movement.setPosition(selectedElement, finalX, finalY, finalZ)
			else
				Movement.setPosition(selectedElement, waterX, waterY, waterZ)
			end
		end
	elseif (surfaceFound) then
		if (not collisionless) then
			local finalX, finalY, finalZ = getCoordsWithBoundingBox(surfaceX, surfaceY, surfaceZ)
			Movement.setPosition(selectedElement, finalX, finalY, finalZ)
		else
			Movement.setPosition(selectedElement, surfaceX, surfaceY, surfaceZ)
		end
	elseif (waterFound) then
		if (not collisionless) then
			local finalX, finalY, finalZ = getCoordsWithBoundingBox(waterX, waterY, waterZ)
			Movement.setPosition(selectedElement, finalX, finalY, finalZ)
		else
			Movement.setPosition(selectedElement, waterX, waterY, waterZ)
		end
	else
		Movement.setPosition(selectedElement, targetX, targetY, targetZ)
	end

	rotX, rotY, rotZ = getMovementRotation(selectedElement)
end

-- PUBLIC
function freecam.attachElement(element)
	if exports.edf:isRotatableMarker(element) then
		clearElementQuat(element)
	end
	if (not selectedElement and not isCursorShowing()) then
		-- get element info
	    selectedElement = element
		-- do not attach if it's not really an element
		if not isElement(selectedElement) then
			selectedElement = nil
			return false
		end
		--EDF implementation
		if getResourceFromName"edf" and exports.edf:edfGetParent(element) ~= element then
			if (getElementType(element) == "object") then
				rotationless = false
				rotX, rotY, rotZ = getMovementRotation(element)
				scale = exports.edf:edfGetElementScale(element)
				collisionless = false
				minZ = select(3, exports.edf:edfGetElementBoundingBox(element))
				centerToBaseDistance = exports.edf:edfGetElementDistanceToBase(element)
			end
		else
			if (getElementType(element) == "vehicle") then
				rotationless = false
				rotX, rotY, rotZ = getMovementRotation(element)
				collisionless = false
				minZ = select(3, getElementBoundingBox(element))
				centerToBaseDistance = getElementDistanceFromCentreOfMassToBaseOfModel(element)
			elseif (getElementType(element) == "object") then
				rotationless = false
				rotX, rotY, rotZ = getMovementRotation(element)
				scale = exports.edf:edfGetElementScale(element)
				collisionless = false
				minZ = select(3, getElementBoundingBox(element))
				centerToBaseDistance = getElementDistanceFromCentreOfMassToBaseOfModel(element)
			elseif exports.edf:isRotatableMarker(element) then
				rotationless = false
				collisionless = true
				rotX, rotY, rotZ = getMovementRotation(element)
			elseif (getElementType(element) == "ped") then
				rotationless = false
				rotZ = select(3, getMovementRotation(element))
				collisionless = false
				minZ = select(3, getElementBoundingBox(element))
				centerToBaseDistance = getElementDistanceFromCentreOfMassToBaseOfModel(element)
			else
				rotationless = true
				collisionless = true
			end
		end
	    -- add events, bind keys
		freecam.enable()
	    return true
	else
	    return false
	end
end

function freecam.detachElement()
	if not selectedElement then
		return false
	end
	-- remove events, unbind keys
	freecam.disable()

	-- fix for local elements
	if not isElementLocal(selectedElement) then

		-- sync position/rotation
		local tempPosX, tempPosY, tempPosZ = getElementPosition(selectedElement)

		triggerServerEvent("syncProperty", localPlayer, "position", {tempPosX, tempPosY, tempPosZ}, exports.edf:edfGetAncestor(selectedElement))
		if exports.edf:isRotatableMarker(selectedElement) then
			triggerServerEvent("syncProperty", localPlayer, "target", getElementData(selectedElement, "target") or "", exports.edf:edfGetAncestor(selectedElement))
		elseif hasRotation[getElementType(selectedElement)] then
			triggerServerEvent("syncProperty", localPlayer, "rotation", {rotX, rotY, rotZ}, exports.edf:edfGetAncestor(selectedElement))
		end
		if (getElementType(selectedElement) == "object") then
			triggerServerEvent("syncProperty", localPlayer, "scale", scale, exports.edf:edfGetAncestor(selectedElement))
		end
	end
	selectedElement = nil

	-- clear variables
	camX, camY, camZ = nil, nil, nil
	if (not rotationless) then
		rotX, rotY, rotZ = nil, nil, nil
	end
	rotationless = nil
	if (not collisionless) then
		minZ = nil
		centerToBaseDistance = nil
	end
	collisionless = nil
	return true
end

function freecam.enable()
	if isEnabled then
		return false
	end
	addEventHandler("onClientRender", root, onClientRender_freecam)
	bindControl("quick_rotate_increase", "down", rotateWithMouseWheel) --rotate left
	bindControl("quick_rotate_decrease", "down", rotateWithMouseWheel) --rotate right
	bindControl("zoom_in", "down", Movement.zoom) --zoom in
	bindControl("zoom_out", "down", Movement.zoom) --zoom out
	isEnabled = true
end

function freecam.disable()
	if (not isEnabled) then
		return false
	end
	removeEventHandler("onClientRender", root, onClientRender_freecam)
	unbindControl("quick_rotate_increase", "down", rotateWithMouseWheel) --rotate left
	unbindControl("quick_rotate_decrease", "down", rotateWithMouseWheel) --rotate right
	unbindControl("zoom_in", "down", Movement.zoom) --zoom in
	unbindControl("zoom_out", "down", Movement.zoom) --zoom out
	isEnabled = false
end
