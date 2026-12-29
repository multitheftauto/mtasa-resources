local ui = GUIState.properties
-- Dropdown menus need space below the last field.
local dropdown = {markerType = true, colshapeType = true, weaponID = true, pickupType = true, selection = true}

local nextY, contentHeight = ui.firstFieldY, 0
ui.controls = {}

local function findField(name)
	for _, control in ipairs(ui.controls) do
		if control.datafield == name then return control end
	end
end

-- Keep the bottom of the model at the same height when its bounds change.
local function adjustModelHeight(control, element)
	local previous = select(3, getElementBoundingBox(element)) or 0
	control:addChangeHandler(function()
		local minZ = select(3, getElementBoundingBox(element))
		if not minZ then return end
		local position = findField("position")
		if position then
			local value = position:getValue()
			if value[3] then position:setValue({value[1], value[2], value[3] - (minZ - previous)}) end
		end
		previous = minZ
	end)
end

local function changed()
	ui.setChanged(true)
	editor_main.updateArrowMarker()
end

local function addControl(field, definition, value, preview)
	local kind = definition.datatype
	local prototype = editingControl[kind]
	if not prototype then
		outputDebugString("Unknown editing control: " .. tostring(kind), 2)
		return
	end

	local label = definition.friendlyname or field
	local parameters = ui.fieldOptions(nextY)
	parameters.window, parameters.dropHeight = ui.window, 200
	parameters.label, parameters.datafield = label, field
	parameters.validvalues, parameters.value = definition.validvalues, value
	local model
	if prototype == editingControl.vehicleupgrades then
		model = findField("model")
		parameters.vehicle = ui.element or (model and model:getValue())
	end

	local control = prototype:create(parameters)
	control:addChangeHandler(changed)
	if kind == "number" or kind == "integer" or kind == "natural" then
		control.numeric = true
		control.required = definition.required
	end
	if preview then
		control:addChangeHandler(function(input)
			if not input.numeric or input:getValue() ~= nil then preview(input) end
		end)
	end
	if model then
		model:addChangeHandler(function()
			control:setVehicle(ui.element or model:getValue())
		end)
	end
	if field == "model" and ui.element and (ui.elementType == "object" or ui.elementType == "vehicle") then
		adjustModelHeight(control, ui.element)
	end

	table.insert(ui.controls, control)
	control.originalValue = control:getValue()
	local height = prototype.default.height
	control.caption = ui.caption(label, nextY, height)
	ui.describeControl(control, control.caption, definition.description)
	nextY = nextY + height + 5
	contentHeight = math.max(contentHeight, nextY + (dropdown[kind] and 205 or 0))
end

function ui.clearControls()
	for _, control in ipairs(ui.controls) do
		destroyElement(control.caption)
		control:destroy()
	end
	ui.controls = {}
	nextY, contentHeight = ui.firstFieldY, 0
end

local definitions = GUIState.definitions.elements

-- The editor stores logical parents separately from the flat map container.
local function descendants(element)
	local children = {}
	for _, child in ipairs(getElementChildren(getElementParent(element))) do
		local parent = getElementData(child, "me:parent", false)
		if parent then
			children[parent] = children[parent] or {}
			table.insert(children[parent], child)
		end
	end
	local ignored = {element}
	for _, parent in ipairs(ignored) do
		for _, child in ipairs(children[parent] or {}) do
			if child ~= element then table.insert(ignored, child) end
		end
	end
	return ignored
end

function ui.getParent(element)
	local parent = getElementData(element, "me:parent")
	if parent and getElementType(parent) ~= "map" then return parent end
end

local function setupParent(element, definition)
	ui.parent:setFilter(definition.parents, descendants(element))
	if not ui.parent:setValue(ui.getParent(element)) then ui.parent:setValue(nil) end
	ui.parent.originalValue = ui.parent:getValue()
	guiSetText(ui.parentLabel, definition.parentName or "parent")
	ui.describeControl(ui.parent, ui.parentLabel, definition.parentDescription or "This element's parent for the map tree structure")
end

local function supportsModel(element, models)
	if not element or not models then return true end
	local model = getElementModel(element)
	for _, candidate in pairs(models) do
		if tonumber(candidate) == model then return true end
	end
	return false
end

-- Existing elements preview changes locally until the user applies or cancels.
function ui.validCoordinates(value)
	for i = 1, 3 do
		local coordinate = value[i]
		if not coordinate or coordinate ~= coordinate or math.abs(coordinate) >= math.huge then return false end
	end
	return true
end

local function editField(element, field, datatype)
	if field == "position" then
		return {edf.edfGetElementPosition(element)}, function(control)
			local v = control:getValue()
			if ui.validCoordinates(v) then edf.edfSetElementPosition(element, v[1], v[2], v[3], false) end
		end
	elseif field == "rotation" then
		if datatype == "number" then
			return select(3, edf.edfGetElementRotation(element)), function(control)
				edf.edfSetElementRotation(element, 0, 0, control:getValue(), false)
			end
		end
		return {edf.edfGetElementRotation(element)}, function(control)
			local v = control:getValue()
			if ui.validCoordinates(v) then edf.edfSetElementRotation(element, v[1], v[2], v[3], false) end
		end
	elseif field == "dimension" then
		return getElementData(element, "me:dimension") or 0
	elseif field == "interior" then
		return edf.edfGetElementInterior(element), function(control)
			edf.edfSetElementInterior(element, control:getValue(), false)
		end
	elseif field == "alpha" then
		return edf.edfGetElementAlpha(element) or 255
	end
	return edf.edfGetElementProperty(element, field), function(control)
		if edf.edfSetElementProperty(element, field, control:getValue(), false) and datatype == "pickupType" then
			local amount = findField("amount")
			if amount then edf.edfSetElementProperty(element, "amount", amount:getValue(), false) end
		end
	end
end

local function addSelectionLock(element)
	-- "locked" is also a vehicle property. This control only affects the editor.
	local locked = exports.editor_main:isElementLocked(element)
	addControl(nil, {
		datatype = "selection", friendlyname = "locked-s",
		description = "Locked selection", validvalues = {"false", "true"},
	}, locked and "true" or "false", function(control)
		exports.editor_main:lockSelectedElement(element, control:getValue() == "true")
	end)
end

function ui.buildFields(elementType, resourceName)
	local resource = definitions[resourceName] or definitions.editor_main
	local definition = assert(resource and resource[elementType], "Missing EDF for " .. elementType)
	local element = ui.element
	if element then setupParent(element, definition) end

	local fields = {}
	for name in pairs(definition.data) do table.insert(fields, name) end
	table.sort(fields, function(a, b) return definition.data[a].index < definition.data[b].index end)
	for _, name in ipairs(fields) do
		local field = definition.data[name]
		if supportsModel(element, field.validModels) then
			local value, preview
			if element then
				value, preview = editField(element, name, field.datatype)
			else
				value = ui.creation.parameters[name]
				if value == nil then value = field.default end
			end
			addControl(name, field, value, preview)
		end
	end
	if element then addSelectionLock(element) end
	ui.sizeContent(math.max(nextY, contentHeight))
end
