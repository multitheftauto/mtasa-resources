local Vector3D = collisionTest.Vector3D
local editor = EditorState

local g_colless = {}

local isColless = {
	marker = true,
	vehicle = true,
	pickup = true,
	ped = true,
}
local noInteriors = {
	marker = true,
	pickup = true,
	water = true,
}

local function intersection(start, finish, element, kind)
	if kind == "water" then
		local x, y, z = getWaterVertexPosition(element, 1)
		local right = getWaterVertexPosition(element, 2)
		local _, top = getWaterVertexPosition(element, 3)
		if not (x and right and top) then return end
		local center = Vector3D:new((x + right)/2, (y + top)/2, z)
		return collisionTest.Rectangle(start, finish, center, right - x, top - y)
	end

	if kind == "vehicle" then
		local bounds = {getElementBoundingBox(element)}
		local matrix = bounds[1] and getElementMatrix(element)
		if matrix then return collisionTest.Box(start, finish, matrix, bounds) end
	end

	local center = Vector3D:new(getElementPosition(element))
	if kind == "marker" then
		local markerType, size = getMarkerType(element), getMarkerSize(element)
		if markerType == "cylinder" or markerType == "checkpoint" then
			local height = markerType == "checkpoint" and 60 * size or size
			return collisionTest.Cylinder(start, finish, center, size, height)
		end
		return collisionTest.Sphere(start, finish, center, size)
	end
	local radius = kind == "pickup" and 1 or getElementRadius(element)
	if radius then return collisionTest.Sphere(start, finish, center, radius) end
end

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
		if isColless[elementType] or (elementType == "object" and editor.sensitivityMode) then
			g_colless[source] = true
		end
		-- This fixes peds being dark, even though setElementLighting is meant
		-- to be called every frame to work, calling it once seems to fix the problem.
		if elementType == "ped" then
			setElementLighting(source, 0.5)
		end
	end
)

addEventHandler("onClientElementStreamOut", root, function()
	g_colless[source] = nil
end)

function processLineForElements(startX, startY, startZ, endX, endY, endZ)
	local start = Vector3D:new(startX, startY, startZ)
	local finish = Vector3D:new(endX, endY, endZ)
	local dimension = getWorkingDimension()
	local nearest, distance = false, math.huge
	local function consider(element, kind)
		if element == editor.arrowMarker or getElementDimension(element) ~= dimension then return end
		if not noInteriors[kind] and getElementInterior(element) ~= editor.workingInterior then return end
		if kind == "object" and (isColPatchObject(element) or getElementData(element, "edf:dummy", false)) then return end

		local hit = intersection(start, finish, element, kind)
		if not hit then return end
		local squared = (hit.x-startX)^2 + (hit.y-startY)^2 + (hit.z-startZ)^2
		if squared < distance then
			nearest, distance, finish = element, squared, hit
		end
	end

	for element in pairs(g_colless) do
		if isElement(element) then
			consider(element, getElementType(element))
		else
			g_colless[element] = nil
		end
	end
	-- Water polygons do not emit stream-in events.
	for _, water in ipairs(getElementsByType("water")) do
		consider(water, "water")
	end
	if nearest then return nearest, finish.x, finish.y, finish.z end
	return false
end

function getTargetedElement(hitX, hitY, hitZ)
	local blip = editor.targetBlip()
	if blip then return blip, getElementPosition(blip) end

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

	local shape, sx, sy, sz = editor.targetShape(camX, camY, camZ, targetX, targetY, targetZ)
	if shape then return shape, sx, sy, sz end

	local area, ax, ay, az = editor.targetRadarArea(camX, camY, camZ, targetX, targetY, targetZ)
	if area then return area, ax, ay, az end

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
	if not endX then return camX, camY, camZ end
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
end
