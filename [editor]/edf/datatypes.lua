local c = {}
EDFProperties.convert = c

c.string = tostring
c.number = tonumber
c.radius = function(value) return tonumber(value) end

function c.integer(value)
	local number = tonumber(value)
	if number and number % 1 == 0 then return number end
	return nil
end

function c.natural(value)
	local number = c.integer(value)
	if number and number >= 0 then return number end
	return nil
end

function c.boolean(value)
	if type(value) == "boolean" then return value end
	if value == "true" then return true end
	if value == "false" then return false end
	return nil
end

function c.colour(value)
	local color = tostring(value):upper()
	if getColorFromString(color) then return color end
	if getColorFromString("#" .. color) then return "#" .. color end
	return nil
end
c.color = c.colour

function c.element(id, kind)
	local element = id
	if type(id) == "string" then element = getElementByID(id) end
	if not isElement(element) then return nil end
	if not kind then return element end
	local actual = getElementType(element)
	if type(kind) ~= "table" then return actual == kind and element or nil end
	for _, allowed in ipairs(kind) do
		if actual == allowed then return element end
	end
	return nil
end

function c.plate(value)
	if value == nil then return nil end
	local plate = tostring(value)
	if #plate <= 8 then return plate:gsub("[^%d%a ]", ""):upper() end
	return nil
end

local function numericID(valid)
	return function(value)
		local id = c.integer(value)
		if id and valid(id) then return id end
		return nil
	end
end

c.objectID = numericID(function(id)
	return (id >= 615 and id <= 18630) or (id >= 321 and id <= 373)
end)
c.blipID = numericID(function(id) return id >= 0 and id <= 63 end)
c.vehicleID = numericID(getVehicleNameFromModel)
c.weaponID = numericID(getWeaponNameFromID)

local skins = {}
for _, id in ipairs(getValidPedModels()) do skins[id] = true end
c.skinID = numericID(function(id) return skins[id] end)

function c.pickupType(value)
	if value == "health" or value == "armor" then return value end
	return c.weaponID(value)
end

local function choice(options)
	return function(value)
		if options[value] then return value end
		return nil
	end
end

c.markerType = choice({arrow = true, checkpoint = true, corona = true, cylinder = true, ring = true})
local shapes = {
	circle = "colcircle", sphere = "colsphere", tube = "coltube",
	rectangle = "colrectangle", square = "colrectangle", cube = "colcube", cuboid = "colcube",
}
function c.colshapeType(value)
	if type(value) == "string" then return shapes[(value:gsub("^col", ""))] end
end

function c.coord3d(value)
	if type(value) == "string" then value = split(value, 44) end
	if type(value) ~= "table" then return nil end
	local x, y, z = tonumber(value[1]), tonumber(value[2]), tonumber(value[3])
	if x and y and z then return {x, y, z} end
	return nil
end

function c.camera(value)
	if type(value) == "string" then
		local parts = split(value, 44)
		value = {parts, {parts[4], parts[5], parts[6]}}
	end
	if type(value) == "table" then
		local origin, target = c.coord3d(value[1]), c.coord3d(value[2])
		if origin and target then return {origin, target} end
	end
	return nil
end

function c.selection(value, options)
	if not options then return value end
	if type(value) ~= "string" then return false end
	for _, option in ipairs(options) do
		if option == value then return value end
	end
	return options[1]
end
