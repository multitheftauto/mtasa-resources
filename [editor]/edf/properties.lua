-- Keep each native getter beside its setter. Missing operations use element data.
local clientSide = isClient()

local function field(get, set)
	return {get = get, set = set}
end

local function dataDefault(key, default)
	return field(function(element)
		return getElementData(element, key) or default
	end)
end

local function requireValue(set)
	return function(element, value)
		if not value then return false end
		return set(element, value)
	end
end

local function boundedInteger(get, set, minimum, maximum)
	return field(get, function(element, value)
		value = tonumber(value)
		if not value or value % 1 ~= 0 or value < minimum or value > maximum then return false end
		return set(element, value)
	end)
end

-- EDF selection fields use the strings "true" and "false".
local function flagSetter(set)
	return function(element, value)
		return set(element, value == "true")
	end
end

local function objectFlag(key, get, set, default)
	return field(function(element)
		if get then return tostring(get(element)) end
		local value = getElementData(element, key)
		return tostring(value == "true" or (value == false and default))
	end, function(element, value)
		if set then return set(element, value == "true") end
		return setElementData(element, key, tostring(value == "true"))
	end)
end

local function getCollisions(element)
	local value = getElementData(element, "collisions")
	return tostring(value == "true" or value == false)
end

local function storeCollisions(element, value)
	return setElementData(element, "collisions", value == "false" and "false" or "true")
end

-- Only peds and vehicles preview collision changes directly on the client.
local collisions = field(getCollisions, clientSide and flagSetter(setElementCollisionsEnabled) or storeCollisions)
local model = field(getElementModel, requireValue(setElementModel))
local health = field(getElementHealth, setElementHealth)

local function colorField(get, set)
	return field(function(element)
		-- GUI controls take RGBA components. Maps store hexadecimal strings.
		if clientSide then return {get(element)} end
		local r, g, b, a = get(element)
		if not r or not g or not b then return false end
		return string.format("#%02x%02x%02x%02x", r, g, b, a or 255)
	end, function(element, value)
		if not value then return false end
		local r, g, b, a = getColorFromString(value)
		if not r then return false end
		return set(element, r, g, b, a)
	end)
end

local function vehicleColor(slot)
	local first = (slot - 1) * 3 + 1
	return field(function(vehicle)
		local r, g, b = select(first, getVehicleColor(vehicle, true))
		return {r, g, b}
	end, function(vehicle, value)
		if not value then return false end
		local r, g, b = getColorFromString(value)
		if not r then return false end
		local colors = {getVehicleColor(vehicle, true)}
		colors[first], colors[first + 1], colors[first + 2] = r, g, b
		return setVehicleColor(vehicle, unpack(colors, 1, 12))
	end)
end

local function replaceUpgrades(vehicle, current, upgrades)
	for _, id in ipairs(current) do
		if not removeVehicleUpgrade(vehicle, id) then return false end
	end
	for _, id in ipairs(upgrades) do
		if not addVehicleUpgrade(vehicle, id) then return false end
	end
	return true
end

local function setUpgrades(vehicle, upgrades)
	if type(upgrades) ~= "table" then return false end
	local previous = getVehicleUpgrades(vehicle)
	if not previous then return false end
	if replaceUpgrades(vehicle, previous, upgrades) then return true end
	replaceUpgrades(vehicle, getVehicleUpgrades(vehicle) or {}, previous)
	return false
end

local function getTargetSize(element)
	local size = getElementData(element, "targetsize")
	if size == -1 then return nil end
	return size
end

local function refreshArrow(element)
	return edfApplyMarkerTargetArrowProperties(element,
		getElementData(element, "targetcolor"), getElementData(element, "targetsize"))
end

local function getPickupKind(element)
	local kind = getPickupType(element)
	if kind == 0 then return "health" end
	if kind == 1 then return "armor" end
	if kind == 2 then return getPickupWeapon(element) end
	if kind == 3 then return "Custom" end
end

local function pickupAmount(element)
	if getPickupType(element) == 2 then return getPickupAmmo(element) end
	return getPickupAmount(element)
end

local function setPickup(element, kind, amount)
	if not kind or not amount or amount < 0 then return false end
	if kind == "health" or kind == "armor" then
		return setPickupType(element, kind == "health" and 0 or 1, math.min(amount, 100))
	end
	if not tonumber(kind) then return false end
	return setPickupType(element, 2, kind, amount)
end

local shapeSize = field(nil, function(_, value)
	return type(value) == "number" and value > 0 and value < math.huge
end)

-- Water vertices occupy the even XY grid. Move opposite edges symmetrically
-- where possible and keep the same grid alignment when undoing a resize.
local function waterSize(axis)
	local function get(element)
		local a = select(axis, getWaterVertexPosition(element, 1))
		local b = select(axis, getWaterVertexPosition(element, axis + 1))
		-- A triangle's tip can lie below its base. Sizes are unsigned.
		return math.abs(b - a)
	end
	return field(get, function(element, value)
		local size = tonumber(value)
		if not size or size < 2 or size > 5996 or size % 2 ~= 0 then return false end
		local old = get(element)
		if old == size then return true end
		local corners = {}
		for i = 1, 4 do
			local x, y, z = getWaterVertexPosition(element, i)
			if not x then return false end
			corners[i] = {x, y, z}
		end
		local a, b, c, d = unpack(corners)
		if a[1] ~= c[1] or b[1] ~= d[1] or a[2] ~= b[2] or c[2] ~= d[2] then return false end
		local low = a[axis] - 2 * (math.floor(size / 4) - math.floor(old / 4))
		if low < -3000 or low + size > 3000 then return false end
		for i, point in ipairs(corners) do
			local far = i == axis + 1 or i == 4
			point[axis] = low + (far and size or 0)
			if not setWaterVertexPosition(element, i, unpack(point)) then return false end
		end
		return true
	end)
end

local function objectScaleAxis(index)
	return field(function(object)
		return (select(index, getObjectScale(object)))
	end, function(object, value)
		value = tonumber(value)
		if not value or value ~= value or math.abs(value) >= math.huge then return false end
		local scale = {getObjectScale(object)}
		scale[index] = value
		return setObjectScale(object, unpack(scale))
	end)
end

local types = {
	building = {
		model = model,
		collisions = field(getCollisions, not clientSide and storeCollisions),
	},
	editorSound = {
		speed = field(nil, function(_, value)
			return type(value) == "number" and value > 0 and value < math.huge
		end),
		volume = field(nil, function(_, value)
			return type(value) == "number" and value >= 0 and value <= 1
		end),
		maxDistance = field(nil, function(_, value)
			return type(value) == "number" and value % 1 == 0 and value >= 1 and value <= 8191
		end),
	},
	editorSearchLight = {
		length = shapeSize, endRadius = shapeSize,
		startRadius = field(nil, function(_, value) return type(value) == "number" and value >= 0 and value < math.huge end),
		renderSpot = field(nil, function(_, value) return value == "true" or value == "false" end),
	},
	editorLight = {
		radius = shapeSize,
		lightType = field(nil, function(_, value) return value == "Point" or value == "Spot" or value == "Dark" end),
	},
	editorEffect = {
		effect = field(nil, function(_, value) return type(value) == "string" and #value > 0 and #value < 96 end),
		density = field(nil, function(_, value) return type(value) == "number" and value >= 0 and value <= 2 end),
		speed = field(nil, function(_, value) return type(value) == "number" and value >= 0 and value <= 32 end),
		drawDistance = field(nil, function(_, value)
			return type(value) == "number" and value % 1 == 0 and value >= 0 and value <= 8191
		end),
	},
	editorColShape = {
		radius = shapeSize, width = shapeSize, depth = shapeSize, height = shapeSize,
	},
	object = {
		model = model,
		doublesided = objectFlag("doublesided", isElementDoubleSided, setElementDoubleSided, false),
		breakable = objectFlag("breakable", isObjectBreakable, setObjectBreakable, true),
		scale = field(getObjectScale, requireValue(setObjectScale)),
		scaleX = objectScaleAxis(1),
		scaleY = objectScaleAxis(2),
		scaleZ = objectScaleAxis(3),
		collisions = field(getCollisions, not clientSide and storeCollisions),
		moveSpeed = dataDefault("moveSpeed", 1),
		moveDelay = dataDefault("moveDelay", 0),
		moveX = dataDefault("moveX", 0),
		moveY = dataDefault("moveY", 0),
		moveZ = dataDefault("moveZ", 0),
	},
	ped = {
		model = model,
		health = health,
		armor = field(getPedArmor, setPedArmor),
		collisions = collisions,
		rotZ = field(function(ped)
			return select(3, getElementRotation(ped))
		end, function(ped, rotation)
			if not tonumber(rotation) then return false end
			return setElementRotation(ped, 0, 0, rotation)
		end),
	},
	vehicle = {
		model = model,
		health = health,
		collisions = collisions,
		color1 = vehicleColor(1),
		color2 = vehicleColor(2),
		color3 = vehicleColor(3),
		color4 = vehicleColor(4),
		upgrades = field(getVehicleUpgrades, setUpgrades),
		plate = field(getVehiclePlateText, setVehiclePlateText),
		paintjob = field(function(vehicle) return tostring(getVehiclePaintjob(vehicle)) end, setVehiclePaintjob),
		lightsOn = field(function(vehicle)
			local mode = getVehicleOverrideLights(vehicle)
			return mode == 0 and "automatic" or tostring(mode == 2)
		end, function(vehicle, value)
			if value == "automatic" then return setVehicleOverrideLights(vehicle, 0) end
			if value ~= "true" and value ~= "false" then return false end
			return setVehicleOverrideLights(vehicle, value == "true" and 2 or 1)
		end),
		sirens = field(function(vehicle) return tostring(getVehicleSirensOn(vehicle)) end, flagSetter(setVehicleSirensOn)),
		landingGearDown = field(function(vehicle)
			return tostring(getVehicleLandingGearDown(vehicle))
		end, flagSetter(setVehicleLandingGearDown)),
	},
	marker = {
		type = field(getMarkerType, function(element, value)
			if not value or not setMarkerType(element, value) then return false end
			if not edfSetMarkerTarget(element, getElementData(element, "target")) then return false end
			return refreshArrow(element)
		end),
		target = field(function(element)
			return getElementData(element, "target") or ""
		end, function(element, target)
			if clientSide then exports.editor_main:clearElementQuat(element) end
			if not edfSetMarkerTarget(element, target) then return false end
			return refreshArrow(element)
		end),
		size = field(getMarkerSize, function(element, size)
			if not setMarkerSize(element, size or 1) then return false end
			return refreshArrow(element)
		end),
		color = colorField(getMarkerColor, setMarkerColor),
		targetcolor = field(nil, function(element, color)
			return edfApplyMarkerTargetArrowProperties(element, color, getElementData(element, "targetsize"))
		end),
		targetsize = field(getTargetSize, function(element, size)
			return edfApplyMarkerTargetArrowProperties(element, getElementData(element, "targetcolor"), size)
		end),
	},
	checkpoint = {
		targetsize = field(getTargetSize),
	},
	pickup = {
		type = field(getPickupKind, function(element, kind)
			return setPickup(element, kind, pickupAmount(element))
		end),
		amount = field(pickupAmount, function(element, amount)
			return setPickup(element, getPickupKind(element), tonumber(amount))
		end),
		respawn = field(getPickupRespawnInterval, setPickupRespawnInterval),
	},
	radararea = {
		sizeX = field(function(element) return (getRadarAreaSize(element)) end, function(element, x)
			if not x then return false end
			local _, y = getRadarAreaSize(element)
			return setRadarAreaSize(element, x, y)
		end),
		sizeY = field(function(element) return select(2, getRadarAreaSize(element)) end, function(element, y)
			if not y then return false end
			local x = getRadarAreaSize(element)
			return setRadarAreaSize(element, x, y)
		end),
		posX = field(function(element) return (getElementPosition(element)) end, function(element, x)
			if not x then return false end
			local _, y = getElementPosition(element)
			return edfMoveRadarArea(element, x, y)
		end),
		posY = field(function(element)
			local _, y = getElementPosition(element)
			return y
		end, function(element, y)
			if not y then return false end
			local x = getElementPosition(element)
			return edfMoveRadarArea(element, x, y)
		end),
		color = colorField(getRadarAreaColor, setRadarAreaColor),
	},
	blip = {
		color = colorField(getBlipColor, setBlipColor),
		size = field(getBlipSize, requireValue(setBlipSize)),
		icon = field(getBlipIcon, requireValue(setBlipIcon)),
		visibleDistance = boundedInteger(getBlipVisibleDistance, setBlipVisibleDistance, 0, 65535),
		ordering = boundedInteger(getBlipOrdering, setBlipOrdering, -32768, 32767),
	},
	water = {
		shallow = field(function(element)
			local value = getElementData(element, "shallow", false)
			return value == true or value == "true" or value == "1" or value == 1
		end, function(_, value) return type(value) == "boolean" end),
		sizeX = waterSize(1),
		sizeY = waterSize(2),
	},
}

if not clientSide then
	local frozen = field(nil, flagSetter(setElementFrozen))
	types.ped.frozen = frozen
	types.vehicle.frozen = frozen
	types.vehicle.locked = field(nil, flagSetter(setVehicleLocked))
end

EDFProperties = {types = types}
