local ui = GUIState.properties
local layout = ui.layout

local nextY, contentHeight = layout.control.baseY, 0
local captions = {}
ui.controls = {}
ui.previous = {}

local function findField(name)
	for _, control in ipairs(ui.controls) do
		if control:getDataField() == name then return control end
	end
end

local function linkUpgrades(upgrades)
	local model = findField("model")
	if not model then return end
	model:addChangeHandler(function()
		local value = model:getValue()
		if value ~= upgrades:getCurrentModel() then
			upgrades:addCompatibleUpgrades(value)
		end
	end)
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
			position:setValue({value[1], value[2], value[3] - (minZ - previous)})
		end
		previous = minZ
	end)
end

local function changed()
	ui.setChanged(true)
	editor_main.updateArrowMarker()
end

function ui.addControl(field, definition, value, preview)
	local kind = definition.datatype
	local prototype = editingControl[kind]
	if not prototype then
		outputDebugString("Unknown editing control: " .. tostring(kind), 2)
		return
	end

	local label = definition.friendlyname or field
	local parameters = {
		x = layout.control.x, y = nextY, width = layout.control.width,
		relative = false, window = ui.window, parent = ui.pane,
		label = label, dropHeight = 200, datafield = field,
		validvalues = definition.validvalues, value = value,
	}
	if prototype == editingControl.vehicleupgrades then parameters.vehicle = ui.element end

	local control = prototype:create(parameters)
	control:addChangeHandler(changed)
	if preview then control:addChangeHandler(preview) end
	if prototype == editingControl.vehicleupgrades then linkUpgrades(control) end
	if ui.element and field == "model" then
		local elementType = getElementType(ui.element)
		if elementType == "object" or elementType == "vehicle" then
			adjustModelHeight(control, ui.element)
		end
	end

	table.insert(ui.controls, control)
	ui.previous[control] = control:getValue()
	local height = prototype.default.height
	local caption = ui.caption(label, nextY, height)
	captions[control] = caption
	ui.describeControl(control, caption, definition.description)
	nextY = nextY + height + layout.margin.bottom
	contentHeight = math.max(contentHeight, nextY + (layout.endPadding[kind] or 0))
end

function ui.sizeContent()
	guiSetProperty(ui.pane, "ContentArea", string.format("l:%.06f t:%.06f r:%.06f b:%.06f",
		layout.padding.left, layout.padding.top, layout.pane.width - layout.padding.right,
		math.max(nextY, contentHeight)))
end

function ui.clearControls()
	for _, control in ipairs(ui.controls) do
		control:destroy()
		destroyElement(captions[control])
	end
	ui.controls, ui.previous, captions = {}, {}, {}
	nextY, contentHeight = layout.control.baseY, 0
end
