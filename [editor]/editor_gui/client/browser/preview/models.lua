local browser = GUIState.browser
local preview = browser.preview

local create = {}
local update = {}
local pedTimer

function create.vehicleID(model)
	local vehicle = createVehicle(model, preview.x, preview.y, preview.z, 0, 0, preview.angle, "MAP EDIT")
	if not vehicle then return false end
	setElementStreamable(vehicle, false)
	setElementCollisionsEnabled(vehicle, false)
	setElementFrozen(vehicle, true)
	return vehicle
end

function update.vehicleID(vehicle, z, reused)
	for door = 0, 5 do setVehicleDoorState(vehicle, door, 0) end
	if reused then fixVehicle(vehicle) end
	if getVehicleType(vehicle) == "Train" then setTrainDerailed(vehicle, true) end
	setElementPosition(vehicle, preview.x, preview.y, z)
	local radius = getElementRadius(vehicle)
	if not radius or radius <= 0 then radius = 3 end
	local distance = radius * 2.4
	local elevation = radius * 0.6
	local offset = radius * 0.2
	browser.look.distance = radius * 2
	setCameraMatrix(preview.x - distance, preview.y, z + elevation,
		preview.x, preview.y + offset, z)
end

function create.objectID(model)
	return createObject(model, preview.x, preview.y, preview.z, 0, 0, preview.angle, true)
end

function update.objectID(object, z)
	setElementDoubleSided(object, guiCheckBoxGetSelected(browser.gui.doubleside))
	setElementPosition(object, preview.x, preview.y, z)
	local _, _, minZ, _, _, maxZ = getElementBoundingBox(object)
	local vertical = minZ and math.sqrt(minZ * minZ + maxZ * maxZ) * 2 or 0
	local radius = math.max(7, (getElementRadius(object) or 0) * 2.1, vertical)
	local offset = radius * 0.2
	browser.look.distance = radius
	setCameraMatrix(preview.x - radius - offset, preview.y + offset, z + radius * 0.25,
		preview.x - offset, preview.y + offset, z)
end

function create.skinID(model, z)
	local ped = createPed(model, preview.x, preview.y, z, preview.angle)
	if ped then setElementCollisionsEnabled(ped, false) end
	return ped
end

local function cancelPedRotation()
	if pedTimer and isTimer(pedTimer) then killTimer(pedTimer) end
	pedTimer = nil
end

function update.skinID(ped, z)
	cancelPedRotation()
	local angle = preview.angle
	pedTimer = setTimer(function()
		pedTimer = nil
		if isElement(ped) then setElementRotation(ped, 0, 0, angle, "default", true) end
	end, 50, 1)
	browser.look.distance = 3
	setCameraMatrix(preview.x - 5, preview.y, z, preview.x, preview.y, z)
end

function preview.clearModel()
	cancelPedRotation()
	if isElement(browser.mainElement) then
		setElementAlpha(browser.mainElement, 255)
		destroyElement(browser.mainElement)
	end
	browser.mainElement = nil
end

function preview.setModel(model)
	local kind = browser.elementType
	if not model or not create[kind] then return false end
	browser.look.disable()
	local z = preview.z
	if kind ~= "objectID" then z = z + (getTickCount() % 20) / 100 end
	if kind == "vehicleID" then z = z + 0.001 end

	local element = browser.mainElement
	local reused = isElement(element)
	if reused and getElementModel(element) ~= model and not setElementModel(element, model) then
		preview.clearModel()
		reused = false
	end
	if not reused then
		element = create[kind](model, z)
		if not element then return false end
		browser.mainElement = element
		setElementDimension(element, browser.dimension)
		setElementInterior(element, 14)
	end
	update[kind](element, z, reused)
	setElementAlpha(element, 255)
	return true
end
