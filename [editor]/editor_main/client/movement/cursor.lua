local cursor = Movement.cursor

-- TO DO
-- stop game physics from making OBJECTS spin and fall
-- make it possible for elements to hit surfaces properly

local g_screenX,g_screenY = guiGetScreenSize()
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

local ignoreFirst

local hasRotation = {
	object = true,
	player = true,
	vehicle = true,
	ped = true,
}

local onClientMouseMove

local function getCursorRotation(element, order)
	if exports.edf:isRotatableMarker(element) then
		return exports.edf:edfGetElementRotation(element)
	end
	return getElementRotation(element, order or "default")
end

local function getCoordsWithBoundingBox(origX, origY, origZ)
	if (not collisionless) then
		local newX, newY, newZ = origX, origY, origZ
		if ignoreElementWalls then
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

local function processCursorMove(absoluteX, absoluteY)
	if not absoluteX or not absoluteY then
		local relX, relY = getCursorPosition()
		-- brief cursor fix
		if not (relX and relY) then return end
		absoluteX, absoluteY = relX*g_screenX, relY*g_screenY
	end
	-- process line, checking for water and surfaces
	local worldX, worldY, worldZ = getWorldFromScreenPosition(absoluteX, absoluteY, Movement.zoomLimit )
	-- make sure there is a camera position
	if camX and camY then
		local surfaceFound, surfaceX, surfaceY, surfaceZ, element = processLineOfSight(camX, camY, camZ, worldX, worldY, worldZ, true, true, true, true, true, true, false, true, selectedElement)
		local waterFound, waterX, waterY, waterZ = testLineAgainstWater(camX, camY, camZ, worldX, worldY, worldZ)

		-- check if surfaces are not too far
		local surfaceDistance
		local waterDistance
		if (surfaceFound) then
			surfaceDistance = math.sqrt((surfaceX - camX)^2 + (surfaceY - camY)^2 + (surfaceZ - camZ)^2)
			if (surfaceDistance > Movement.maxDistance) then
				surfaceFound = false
			end
		end
		if (waterFound) then
			waterDistance = math.sqrt((waterX - camX)^2 + (waterY - camY)^2 + (waterZ - camZ)^2)
			if (waterDistance > Movement.maxDistance) then
				waterFound = false
			end
		end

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
			if (waterDistance >= surfaceDistance) then
				if (not collisionless) then
					centerToBaseDistance = exports.edf:edfGetElementDistanceToBase(selectedElement)
					local finalX, finalY, finalZ = getCoordsWithBoundingBox(surfaceX, surfaceY, surfaceZ)
					Movement.setPosition(selectedElement, finalX, finalY, finalZ)
				else
					Movement.setPosition(selectedElement, surfaceX, surfaceY, surfaceZ)
				end
			else
				if (not collisionless) then
					centerToBaseDistance = exports.edf:edfGetElementDistanceToBase(selectedElement)
					local finalX, finalY, finalZ = getCoordsWithBoundingBox(waterX, waterY, waterZ)
					Movement.setPosition(selectedElement, finalX, finalY, finalZ)
				else
					Movement.setPosition(selectedElement, waterX, waterY, waterZ)
				end
			end
		elseif (surfaceFound) then
			if (not collisionless) then
				centerToBaseDistance = exports.edf:edfGetElementDistanceToBase(selectedElement)
				local finalX, finalY, finalZ = getCoordsWithBoundingBox(surfaceX, surfaceY, surfaceZ)
				Movement.setPosition(selectedElement, finalX, finalY, finalZ)
			else
				Movement.setPosition(selectedElement, surfaceX, surfaceY, surfaceZ)
			end
		elseif (waterFound) then
			if (not collisionless) then
				centerToBaseDistance = exports.edf:edfGetElementDistanceToBase(selectedElement)
				local finalX, finalY, finalZ = getCoordsWithBoundingBox(waterX, waterY, waterZ)
				Movement.setPosition(selectedElement, finalX, finalY, finalZ)
			else
				Movement.setPosition(selectedElement, waterX, waterY, waterZ)
			end
		else -- in air
			local tempDistance = math.sqrt((worldX - camX)^2 + (worldY - camY)^2 + (worldZ - camZ)^2)
			local distanceRatio = Movement.maxDistance / tempDistance
			local x = camX + (worldX - camX) * distanceRatio
			local y = camY + (worldY - camY) * distanceRatio
			local z = camZ + (worldZ - camZ) * distanceRatio
			Movement.setPosition(selectedElement, x, y, z)
		end
	end
end

local function onClientCursorMove_cursor(_, _, absoluteX, absoluteY )
	if (selectedElement and isElement(selectedElement)) then
		if ignoreFirst then
			ignoreFirst = false
			return
		end
		processCursorMove ( absoluteX, absoluteY )
	else
		selectedElement = nil
		return
	end
end

local function rotateWithMouseWheel(key)
	if not isElement(selectedElement) or rotationless or not getCommandState("mod_rotate") then return end
	rotX, rotY, rotZ = getCursorRotation(selectedElement)
	rotX, rotY, rotZ = Movement.rotateWithMouse(selectedElement, key, rotX, rotY, rotZ)
end

local function zoomWithMouseWheel(key)
	if Movement.zoom(key) and selectedElement then
		onClientCursorMove_cursor(false, false, false, false)
	end
end

-- PUBLIC
function cursor.attachElement(element)
	if exports.edf:isRotatableMarker(element) then
		clearElementQuat(element)
	end
	if selectedElement or not isCursorShowing() then
		return false
	end

	camX, camY, camZ = getCameraMatrix()
	-- get element info
	selectedElement = element

	-- do not attach if it's not really an element
	if not (selectedElement and isElement(selectedElement)) then
		selectedElement = nil
		return false
	end

	--EDF implementation
	if getResourceFromName"edf" and exports.edf:edfGetParent(element) ~= element then
		if (getElementType(element) == "object") then
			rotationless = false
			rotX, rotY, rotZ = getCursorRotation(element)
			scale = getObjectScale(element)
			collisionless = false
			minZ = select(3, exports.edf:edfGetElementBoundingBox(element))
		end
	else
		if (getElementType(element) == "vehicle") or (getElementType(element) == "object") then
			rotationless = false
			rotX, rotY, rotZ = getCursorRotation(element)
			collisionless = false
			minZ = select(3, getElementBoundingBox(element))
			if (getElementType(element) == "object") then
				scale = getObjectScale(element)
			end
		elseif exports.edf:isRotatableMarker(element) then
			rotationless = false
			collisionless = true
			rotX, rotY, rotZ = getCursorRotation(element)
		elseif (getElementType(element) == "ped") then
			rotationless = false
			rotZ = select(3, getCursorRotation(element))
			collisionless = false
			minZ = select(3, getElementBoundingBox(element))
		else
			rotationless = true
			collisionless = true
		end
	end

	cursor.enable()

	return true
end

function cursor.detachElement()
	if not selectedElement then
		return false
	end

	-- remove events, unbind keys
	cursor.disable()

	-- fix for local elements
	if not isElementLocal(selectedElement) then
		-- sync position/rotation
		local tempPosX, tempPosY, tempPosZ = getElementPosition(selectedElement)

		triggerServerEvent("syncProperty", localPlayer, "position", {tempPosX, tempPosY, tempPosZ}, exports.edf:edfGetAncestor(selectedElement))
		if exports.edf:isRotatableMarker(selectedElement) then
			triggerServerEvent("syncProperty", localPlayer, "target", getElementData(selectedElement, "target") or "", exports.edf:edfGetAncestor(selectedElement))
		elseif hasRotation[getElementType(selectedElement)] then
			rotX, rotY, rotZ = getCursorRotation(selectedElement, "ZYX")
			triggerServerEvent("syncProperty", localPlayer, "rotation", {rotX, rotY, rotZ}, exports.edf:edfGetAncestor(selectedElement))
		end
		if (getElementType(selectedElement) == "object") then
			scale = getObjectScale(selectedElement)
			triggerServerEvent("syncProperty", localPlayer, "scale", scale, exports.edf:edfGetAncestor(selectedElement))
		end
	end
	selectedElement = nil

	-- clear variables
	camX, camY, camZ = nil, nil, nil
	rotX, rotY, rotZ = nil, nil, nil
	scale = nil
	rotationless = nil
	minZ = nil
	collisionless = nil

	return true
end

function cursor.disable()
	if isEnabled then
		removeEventHandler("onClientCursorMove", root, onClientCursorMove_cursor)
		unbindControl("quick_rotate_increase", "down", rotateWithMouseWheel)
		unbindControl("quick_rotate_decrease", "down", rotateWithMouseWheel)
		unbindControl("zoom_in", "down", zoomWithMouseWheel)
		unbindControl("zoom_out", "down", zoomWithMouseWheel)
		isEnabled = false
	end
	return true
end

function cursor.enable()
	if not isEnabled then
		ignoreFirst = true
		addEventHandler("onClientCursorMove", root, onClientCursorMove_cursor)
		bindControl("quick_rotate_increase", "down", rotateWithMouseWheel)
		bindControl("quick_rotate_decrease", "down", rotateWithMouseWheel)
		bindControl("zoom_in", "down", zoomWithMouseWheel)
		bindControl("zoom_out", "down", zoomWithMouseWheel)
		setTimer(processCursorMove, 50, 1) --Lazy but we have to wait for MTA to switch modes
		isEnabled = true
	end
	return true
end
