local Vector3D = collisionTest.Vector3D
local editor = EditorState

local g_colless = {}

local isColless = {
	marker = true,
	vehicle = true,
	pickup = true,
	ped = true,
	water = true,
}
local noInteriors = {
	marker = true,
	pickup = true,
	water = true,
}

local hitComponents = function (hit)
	if hit then return hit.x, hit.y, hit.z
	else return nil end
end

local commonIntersection = function (startX, startY, startZ, endX, endY, endZ, centerX, centerY, centerZ, element)
	local _start = Vector3D:new(startX, startY, startZ)
	local _end = Vector3D:new(endX, endY, endZ)
	local _center = Vector3D:new(centerX, centerY, centerZ)

	local elementType = getElementType(element)
	local radius
	if (elementType == "pickup") then
		radius = 1
	elseif (elementType == "marker") then
		radius = getMarkerSize(element)
	else
		radius = getElementRadius(element)
	end
	return hitComponents(collisionTest.Sphere(_start, _end, _center, radius))
end

local specialIntersections = {
	marker = function (startX, startY, startZ, endX, endY, endZ, centerX, centerY, centerZ, element)
		local markerType = getMarkerType(element)
		local _start = Vector3D:new(startX, startY, startZ)
		local _end = Vector3D:new(endX, endY, endZ)
		local _center = Vector3D:new(centerX, centerY, centerZ)
		local size = getMarkerSize(element)

		if markerType == "corona" or markerType == "ring" or markerType == "arrow" then
			return hitComponents(collisionTest.Sphere(_start, _end, _center, size))
		elseif markerType == "cylinder" then
			return hitComponents(collisionTest.Cylinder(_start, _end, _center, size, size))
		elseif markerType == "checkpoint" then
			return hitComponents(collisionTest.Cylinder(_start, _end, _center, size, 60 * size))
		end
	end,
	water = function (startX, startY, startZ, endX, endY, endZ, centerX, centerY, centerZ, element)
		local _start = Vector3D:new(startX, startY, startZ)
		local _end = Vector3D:new(endX, endY, endZ)
		local _center = Vector3D:new(centerX, centerY, centerZ)
		--
		local x1 = getWaterVertexPosition ( element, 1 )
		local x2,y1 = getWaterVertexPosition ( element, 2 )
		--
		local sizeX = x2 - x1
		--
		local _,y2 = getWaterVertexPosition ( element, 3 )
		local sizeY = y2 - y1

		return hitComponents(collisionTest.Rectangle(_start, _end, _center, sizeX, sizeY))
	end,
}

function makeVehicleStatic(vehicle)
	vehicle = vehicle or source
	setVehicleDamageProof(vehicle, true)
	setElementFrozen(vehicle, true)
	setElementCollisionsEnabled(vehicle, false)
end
addEventHandler("doSetVehicleStatic", root, makeVehicleStatic)

function makePedStatic(ped)
	ped = ped or source
	setElementCollisionsEnabled ( ped, false )
end
addEventHandler("doSetPedStatic", root, makePedStatic)

function initializeStreamedElements()
	-- loop through collisionless elements, get a table of streamed ones, and freeze vehicles
	for eType in pairs(isColless) do
		for k, element in pairs(getElementsByType(eType)) do
			if eType == "vehicle" then
				makeVehicleStatic(element)
			elseif eType == "ped" then
				makePedStatic ( element )
			end
			if isElementStreamedIn(element) then
				g_colless[element] = true
			end
		end
	end
end

addEventHandler("onClientElementStreamIn", root,
	function ()
		local elementType = getElementType(source)
		if isColless[elementType] then
			g_colless[source] = true
		end
		-- This fixes peds being dark, even though setElementLighting is meant
		-- to be called every frame to work, calling it once seems to fix the problem.
		if elementType == "ped" then
			setElementLighting(source, 0.5)
		end
	end
)

addEventHandler("onClientElementStreamOut", root,
	function ()
		if isColless[getElementType(source)] then
			g_colless[source] = nil
		end
	end
)

function processLineForElements(startX, startY, startZ, endX, endY, endZ)
	local foundElement = false
	local hitX, hitY, hitZ = nil, nil, nil
	--limit foundElementDistance to distance to endpoint because the collision check goes past the endpoint for some reason
	local foundElementDistance = math.sqrt((endX-startX)^2 + (endY-startY)^2 + (endZ-startZ)^2)
	for v in pairs(g_colless) do
		while true do
			--forget elements that have been destroyed
			if not isElement(v) then
				g_colless[v] = nil
				break
			end
			--ignore if it's in a different dimension
			if getElementDimension(v) ~= getWorkingDimension() then
				break
			end

			--ignore if its not a valid type
			local strType = getElementType(v)
			if not isColless[strType] and strType ~= "object" then
				g_colless[v] = nil
				break
			end

			--ignore if it's in a different interior
			if not noInteriors[strType] and getElementInterior(v) ~= editor.workingInterior then
				break
			end
			--ignore selection arrow marker
			if v == editor.arrowMarker then
				break
			end
			local centerX, centerY, centerZ = getElementPosition(v)
			local distance = math.sqrt((centerX-startX)^2 + (centerY-startY)^2 + (centerZ-startZ)^2)

			if (distance <= foundElementDistance) then
				local intersection = specialIntersections[getElementType(v)] or commonIntersection
				local _hitX, _hitY, _hitZ = intersection(startX, startY, startZ, endX, endY, endZ, centerX, centerY, centerZ, v)

				if _hitX then
					foundElement = v
					foundElementDistance = distance
					hitX = _hitX
					hitY = _hitY
					hitZ = _hitZ
				end
			end
			break
		end
	end
	return foundElement, hitX, hitY, hitZ
end

function getTargetedElement(hitX, hitY, hitZ)
	local targetX, targetY, targetZ, targetedElement, buildingInfo

	if (editor.mode == editor.CAMERA_MODE) then
		targetX, targetY, targetZ, targetedElement, buildingInfo = processCameraLineOfSight()
	elseif (editor.mode == editor.CURSOR_MODE) then
		targetX, targetY, targetZ, targetedElement, buildingInfo = processCursorLineOfSight()
	end

	local camX, camY, camZ = getCameraMatrix()

	-- check for collisionless elements between camera and collision point
	local tempElement, tempHitX, tempHitY, tempHitZ =
		processLineForElements(camX, camY, camZ, targetX, targetY, targetZ)

	-- if collisionless element was found in front of the collision point, use it
	if (tempElement) then
		targetedElement = tempElement
		targetX, targetY, targetZ = tempHitX, tempHitY, tempHitZ
	end

	if targetedElement then
		if getElementType(targetedElement) == "player" then
			targetedElement = false
		end
	end

	return targetedElement, targetX, targetY, targetZ, buildingInfo
end

function getCameraLine()
	local x, y, z, lookX, lookY, lookZ = getCameraMatrix()
	return x, y, z, lookX, lookY, lookZ
end

-- sets the maximum distance at which an element can be selected
function setMaxSelectDistance(distance)
	assert((distance >= 0), "Distance must be a positive number.")
	editor.maxSelectDistance = distance
	return true
end

function getMaxSelectDistance()
	return editor.maxSelectDistance
end

local function traceEditorLine(camX, camY, camZ, endX, endY, endZ)
	-- get collision point on the line
	local surfaceFound, targetX, targetY, targetZ, targetElement,
            nx, ny, nz, material, lighting, piece,
            buildingId, bx, by, bz, brx, bry, brz, buildingLOD
		= processLineOfSight(camX, camY, camZ, endX, endY, endZ, true, true, true, true, true, false, false, false, localPlayer, true)

	-- Is this a collision patch object
	local cp = targetElement and isColPatchObject(targetElement)
	if cp then
		-- Make it look like we hit a world model
		buildingId, bx, by, bz, brx, bry, brz = cp.id, cp.x, cp.y, cp.z, cp.rx, cp.ry, cp.rz
		targetElement = nil
	end

	-- if there is none, use the end point of the vector as the collision point
	if not surfaceFound then
	    targetX, targetY, targetZ = endX, endY, endZ
	end

	local buildingInfo = buildingId and { LODid=buildingLOD, id=buildingId, x=( bx == 0 and targetX or bx ), y=( by == 0 and targetY or by ), z=( bz == 0 and targetZ or bz ), rx=brx, ry=bry, rz=brz }

	return targetX, targetY, targetZ, targetElement, buildingInfo
end

function processCameraLineOfSight()
	return traceEditorLine(getCameraLine())
end

function processCursorLineOfSight()
	local camX, camY, camZ = getCameraMatrix()
	local _, _, endX, endY, endZ = getCursorPosition()
	return traceEditorLine(camX, camY, camZ, endX, endY, endZ)
end

function toggleSensitivityMode ()
	editor.sensitivityMode = not editor.sensitivityMode
	--Only with objects for now
	for i,element in ipairs(getElementsByType"object") do
		if isElementStreamedIn(element) then
			g_colless[element] = editor.sensitivityMode or nil
		end
	end
	if editor.sensitivityMode then
		addEventHandler ( "onClientElementStreamIn", root, streamInCollessObjects )
		addEventHandler ( "onClientElementStreamOut", root, streamOutCollessObjects )
	else
		removeEventHandler ( "onClientElementStreamIn", root, streamInCollessObjects )
		removeEventHandler ( "onClientElementStreamOut", root, streamOutCollessObjects )
	end
end

function streamInCollessObjects()
	if getElementType(source) == "object" then
		g_colless[source] = true
	end
end

function streamOutCollessObjects()
	if getElementType(source) == "object" then
		g_colless[source] = nil
	end
end
