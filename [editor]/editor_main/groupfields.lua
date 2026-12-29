-- Client and server intersect their own loaded EDF definitions. Never trust a
-- field list supplied by the dialog when applying a patch.
GroupFields = {}
local excluded = {
	id = true, parent = true, position = true, rotation = true, target = true,
	posX = true, posY = true, posZ = true, rotX = true, rotY = true, rotZ = true,
}
local supported = {
	string = true, plate = true, boolean = true, selection = true,
	integer = true, natural = true, number = true, color = true, colour = true,
	objectID = true, vehicleID = true, skinID = true, weaponID = true, blipID = true,
	markerType = true, pickupType = true, colshapeType = true, vehicleupgrades = true,
}

local function schema(element)
	local resource = edf.edfGetCreatorResource(element)
	local definitions
	if localPlayer then
		definitions = resource and EditorState.elementDefinitions[getResourceName(resource)]
		if not definitions and resource == edf.res then definitions = EditorState.elementDefinitions.editor_main end
	else
		local loaded = EditorState.definitions.loaded
		local definition = loaded[resource] or (resource == edf.res and loaded[getThisResource()])
		definitions = definition and definition.elements
	end
	return definitions and definitions[getElementType(element)]
end

local function compatible(a, b)
	if not b or a.datatype ~= b.datatype then return false end
	if a.validvalues == b.validvalues then return true end
	if not a.validvalues or not b.validvalues or #a.validvalues ~= #b.validvalues then return false end
	for i, value in ipairs(a.validvalues) do
		if b.validvalues[i] ~= value then return false end
	end
	return true
end

local function supportsModel(field, model)
	if not field.validModels then return true end
	for _, id in ipairs(field.validModels) do
		if tonumber(id) == model then return true end
	end
	return false
end

function GroupFields.common(elements, newModel)
	local fields = {}
	local firstModel
	for i, element in ipairs(elements) do
		local definition = schema(element)
		if not definition then return {} end
		local model = getElementModel(element)
		if i == 1 then
			firstModel = model
			for name, field in pairs(definition.data) do
				if supported[field.datatype] and not excluded[name] and not name:match("^me:") and not name:match("^edf:") then
					fields[name] = field
				end
			end
		end
		for name, field in pairs(fields) do
			local other = definition.data[name]
			if not compatible(field, other) or not supportsModel(other, model)
				or (newModel and not supportsModel(other, newModel))
				or (field.datatype == "vehicleupgrades" and model ~= firstModel) then
				fields[name] = nil
			end
		end
	end
	return fields
end

local markerTypes = {arrow = true, checkpoint = true, corona = true, cylinder = true, ring = true}
local shapeTypes = {colsphere = true, colcircle = true, coltube = true, colrectangle = true, colcube = true}

local function integer(value)
	return type(value) == "number" and value % 1 == 0
end

function GroupFields.valid(name, field, value)
	if not field then return false end
	local kind = field.datatype
	if name == "alpha" or name == "interior" then return integer(value) and value >= 0 and value <= 255 end
	if name == "dimension" then return integer(value) and value >= 0 and value <= 65535 end
	if kind == "boolean" then return type(value) == "boolean" end
	if kind == "string" then return type(value) == "string" end
	if kind == "plate" then return type(value) == "string" and #value <= 8 end
	if kind == "color" or kind == "colour" then return type(value) == "string" and getColorFromString(value) ~= false end
	if kind == "selection" then
		for _, choice in ipairs(field.validvalues or {}) do
			if choice == value then return true end
		end
		return false
	end
	if kind == "markerType" then return markerTypes[value] == true end
	if kind == "colshapeType" then return shapeTypes[value] == true end
	if kind == "pickupType" and (value == "health" or value == "armor") then return true end
	if kind == "vehicleupgrades" then
		if type(value) ~= "table" or #value > 17 then return false end
		for index, id in pairs(value) do
			if not integer(index) or index < 1 or index > #value or not integer(id) or id < 1000 or id > 1193 then return false end
		end
		return true
	end
	if kind == "number" then return type(value) == "number" and math.abs(value) < math.huge end
	if not integer(value) then return false end
	if kind == "integer" then
		local bounds = field.validvalues
		if not bounds then return true end
		local minimum, maximum = tonumber(bounds[1]), tonumber(bounds[2])
		return (not minimum or value >= minimum) and (not maximum or value <= maximum)
	end
	if kind == "natural" then return value >= 0 end
	if kind == "blipID" then return value >= 0 and value <= 63 end
	if kind == "weaponID" or kind == "pickupType" then return value >= 0 and not not getWeaponNameFromID(value) end
	if kind == "vehicleID" then return value >= 400 and value <= 611 end
	if kind == "skinID" then return value >= 0 and value <= 312 end
	if kind == "objectID" then return value > 0 and value <= 65535 end
	return false
end
