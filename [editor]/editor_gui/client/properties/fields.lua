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

local function bulkChanged(control)
	if not control.cancelled then guiCheckBoxSetSelected(control.caption, true) end
end

local shapeSizes = {radius = true, width = true, depth = true, height = true}

local function updateShapeFields(control)
	local kind = control:getValue()
	local box = kind == "Rectangle" or kind == "Cuboid"
	findField("radius"):setEnabled(not box)
	findField("width"):setEnabled(box)
	findField("depth"):setEnabled(box)
	findField("height"):setEnabled(kind == "Tube" or kind == "Cuboid")
end

local function addControl(field, definition, value, preview, mixed)
	local kind = definition.datatype
	local prototype = editingControl[kind]
	if not prototype then
		outputDebugString("Unknown editing control: " .. tostring(kind), 2)
		return
	end

	local label = definition.friendlyname or field
	local parameters = ui.fieldOptions(nextY)
	if ui.bulk then
		parameters.x, parameters.width = parameters.x + 40, parameters.width - 40
	end
	parameters.window, parameters.dropHeight = ui.window, 200
	parameters.label, parameters.datafield = label, field
	parameters.validvalues, parameters.value = definition.validvalues, value
	if ui.elementType == "water" and field == "shallow" then
		label, parameters.label = "Shallow", "Applies on test or reload"
	end
	if ui.elementType == "editorSound" and field == "volume" then
		parameters.min, parameters.max = 0, 1
	elseif ui.elementType == "editorEffect" and (field == "density" or field == "speed") then
		parameters.min, parameters.max = 0, field == "density" and 2 or 32
	elseif ui.elementType == "editorSearchLight" and field == "startRadius" then
		parameters.min = 0
	elseif (ui.elementType == "editorSearchLight" and (field == "length" or field == "endRadius"))
		or (ui.elementType == "editorColShape" and shapeSizes[field]) or (ui.elementType == "editorLight" and field == "radius") then
		parameters.min = 0.01
	elseif kind == "integer" and definition.validvalues then
		parameters.min, parameters.max = tonumber(definition.validvalues[1]), tonumber(definition.validvalues[2])
	end
	local model
	if prototype == editingControl.vehicleupgrades then
		if not ui.bulk then model = findField("model") end
		parameters.vehicle = ui.element or (model and model:getValue())
	end

	local control = prototype:create(parameters)
	control:addChangeHandler(ui.bulk and bulkChanged or changed)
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
	if not ui.bulk and field == "model" and ui.element and (ui.elementType == "object" or ui.elementType == "building" or ui.elementType == "vehicle") then
		adjustModelHeight(control, ui.element)
	end

	table.insert(ui.controls, control)
	control.originalValue = control:getValue()
	local height = prototype.default.height
	if ui.bulk then
		control.caption = guiCreateCheckBox(10, nextY, 118, 23, label, false, false, ui.pane)
		if mixed then
			control.GUI.mixed = guiCreateLabel(30, nextY + 21, 96, 17, "Mixed", false, ui.pane)
			guiLabelSetColor(control.GUI.mixed, 255, 203, 96)
			height = math.max(height, 38)
		end
	else
		control.caption = ui.caption(label, nextY, height)
	end
	ui.describeControl(control, control.caption, definition.description)
	nextY = nextY + height + 5
	contentHeight = math.max(contentHeight, nextY + (dropdown[kind] and 205 or 0))
	return control
end

local browseButton, previewButton, stopButton

function ui.browseSounds()
	ui.openSoundBrowser(findField)
end

local function previewAudio(button)
	if button ~= "left" then return end
	local bank, id = findField("bankId"):getValue(), findField("soundId"):getValue()
	local volume = findField("volume"):getValue()
	local speed = findField("speed"):getValue()
	if not ui.validSoundSpeed(speed) then return outputMessage("Enter a sound speed greater than zero.", 255, 180, 0) end
	local path = ui.soundPath(findField("url"):getValue())
	if not volume or (path == "" and (not bank or not id)) then
		return outputMessage("Enter a bank ID, sound ID and volume to preview.", 255, 180, 0)
	end
	-- Audition at the listener, even if the placement point is out of range.
	if not ui.playSoundPreview(findField("container"):getValue(), bank, id, findField("looped"):getValue() == "true", volume, speed, path) then
		if path ~= "" then return outputMessage("Audio unavailable. Check the URL or use a file from a running resource.", 255, 180, 0) end
		return outputMessage("Sound unavailable. Check the container, bank ID and sound ID or your GTA audio files.", 255, 180, 0)
	end
end

local lightWarning

function ui.clearControls()
	ui.clearAnimation()
	if lightWarning then
		destroyElement(lightWarning)
		lightWarning = nil
	end
	if previewButton then
		ui.closeSoundBrowser()
		destroyElement(browseButton)
		destroyElement(previewButton)
		destroyElement(stopButton)
		browseButton, previewButton, stopButton = nil, nil, nil
	end
	ui.clearTextures()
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
	elseif field == "shallow" and getElementType(element) == "water" then
		-- Native water has no live setter. Commit the flag only on Apply.
		return edf.edfGetElementProperty(element, field)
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

local function addBulkControl(name, field)
	local value = editField(ui.element, name, field.datatype)
	local mixed = false
	for i = 2, #ui.bulk.elements do
		local other = editField(ui.bulk.elements[i], name, field.datatype)
		if not ui.equalValues(value, other) then
			mixed = true
			break
		end
	end
	addControl(name, field, value, nil, mixed)
end

local function rectangularWater(element)
	local x4, y4 = getWaterVertexPosition(element, 4)
	if not x4 then return false end
	local x1, y1 = getWaterVertexPosition(element, 1)
	local x2, y2 = getWaterVertexPosition(element, 2)
	local x3, y3 = getWaterVertexPosition(element, 3)
	return x1 == x3 and x2 == x4 and y1 == y2 and y3 == y4
end

-- Direction is a shortcut for rotation so moving, saving and undo use the same transform.
local function addLightDirection()
	local rotation, kind = findField("rotation"), findField("lightType")
	local function vector()
		local angles = rotation:getValue()
		if not ui.validCoordinates(angles) then return end
		local x, y, z = editor_main.getEditorLightDirection(unpack(angles))
		return {tonumber(("%.6f"):format(x)), tonumber(("%.6f"):format(y)), tonumber(("%.6f"):format(z))}
	end
	local direction = addControl(nil, {
		datatype = "coord3d", friendlyname = "Direction",
		description = "Spot lights only. Enter a non-zero vector, e.g. 0, 0, -1 for down. The direction is normalized.",
	}, vector())
	local aim = guiCreateButton(10, nextY, 180, 23, "Aim along camera", false, ui.pane)
	direction.GUI.aim = aim
	nextY = nextY + 28
	local syncing = false
	local function refresh()
		if syncing then return end
		local v = vector()
		if not v then return end
		syncing = true
		direction:setValue(v)
		syncing = false
	end
	local function updateEnabled()
		local enabled = kind:getValue() == "Spot"
		for _, widget in pairs(direction.GUI) do guiSetEnabled(widget, enabled) end
		if not enabled then refresh() end
	end
	function direction:validDirection()
		if kind:getValue() ~= "Spot" then return true end
		local v = self:getValue()
		return ui.validCoordinates(v) and (v[1] ~= 0 or v[2] ~= 0 or v[3] ~= 0)
	end
	local function point(x, y, z)
		local pitch = math.deg(math.atan2(math.sqrt(x*x + y*y), -z))
		local yaw = math.deg(math.atan2(-x, y))
		syncing = true
		rotation:setValue({tonumber(("%.5f"):format(pitch)), 0, tonumber(("%.5f"):format(yaw))})
		syncing = false
	end
	direction:addChangeHandler(function()
		if not syncing and kind:getValue() == "Spot" and direction:validDirection() then
			point(unpack(direction:getValue()))
		end
	end)
	direction:addHandler("onClientGUIClick", aim, function()
		local x, y, z, tx, ty, tz = getCameraMatrix()
		point(tx-x, ty-y, tz-z)
		refresh()
	end)
	rotation:addChangeHandler(refresh)
	kind:addChangeHandler(updateEnabled)
	updateEnabled()
end

function ui.buildFields(elementType, resourceName)
	local element = ui.element
	local data
	if ui.bulk then
		data = ui.bulk.fields
	else
		local resource = definitions[resourceName] or definitions.editor_main
		local definition = assert(resource and resource[elementType], "Missing EDF for " .. elementType)
		if element then setupParent(element, definition) end
		data = definition.data
	end

	if elementType == "editorLight" then
		local warning = "Lights can be faint and have no visible glow at the source. You may only see the effect on nearby players or vehicles. Use a searchlight for a visible beam."
		lightWarning = guiCreateLabel(10, nextY, 280, 90, warning, false, ui.pane)
		guiLabelSetColor(lightWarning, 255, 203, 96)
		guiLabelSetHorizontalAlign(lightWarning, "left", true)
		nextY = nextY + 95
	end

	local fields = {}
	local hideSize = false
	if elementType == "water" then
		for _, water in ipairs(ui.bulk and ui.bulk.elements or {element}) do
			if not rectangularWater(water) then hideSize = true break end
		end
	end
	if elementType == "ped" and data.animBlock then
		ui.addAnimation(nextY, data)
		nextY = nextY + 30
	end
	for name in pairs(data) do
		local animation = elementType == "ped" and ui.animationFields[name]
		if not animation and (not hideSize or (name ~= "sizeX" and name ~= "sizeY")) then table.insert(fields, name) end
	end
	table.sort(fields, function(a, b) return data[a].index < data[b].index end)
	for _, name in ipairs(fields) do
		local field = data[name]
		if elementType == "object" and name == "textureReplacements" then
			if element and not ui.bulk then
				ui.addTextures(element, nextY)
				nextY = nextY + 28
			end
		elseif ui.bulk then
			addBulkControl(name, field)
		elseif supportsModel(element, field.validModels) then
			local value, preview
			if element then
				value, preview = editField(element, name, field.datatype)
				if elementType == "object" and name == "scale" and data.scaleX then
					local x, y, z = getObjectScale(element)
					value, preview = x == y and y == z and x or nil, nil
				end
			else
				value = ui.creation.parameters[name]
				if value == nil then value = field.default end
				if elementType == "object" and name:match("^scale[XYZ]$") and value == nil then
					value = ui.creation.parameters.scale or 1
				end
			end
			addControl(name, field, value, preview)
			if elementType == "editorLight" and name == "rotation" then addLightDirection() end
			if elementType == "editorSound" and name == "url" then
				guiEditSetMaxLength(findField("url").GUI.editField, 2048)
			end
			if elementType == "editorSound" and name == "speed" then
				browseButton = guiCreateButton(10, nextY, 120, 23, "Browse sounds...", false, ui.pane)
				previewButton = guiCreateButton(135, nextY, 75, 23, "Preview", false, ui.pane)
				addEventHandler("onClientGUIClick", browseButton, ui.browseSounds, false)
				stopButton = guiCreateButton(215, nextY, 75, 23, "Stop", false, ui.pane)
				addEventHandler("onClientGUIClick", previewButton, previewAudio, false)
				addEventHandler("onClientGUIClick", stopButton, ui.stopSoundPreview, false)
				nextY = nextY + 28
			end
		end
	end
	-- Uniform scale is a shortcut. Only the axes are committed so undo
	-- can restore the original proportions regardless of field order.
	if elementType == "object" and not ui.bulk and findField("scaleX") then
		local uniform = findField("scale")
		uniform.scaleShortcut = true
		uniform:addChangeHandler(function(control)
			local value = control:getValue()
			if value then
				for _, axis in ipairs({"scaleX", "scaleY", "scaleZ"}) do
					findField(axis):setValue(value)
				end
			end
		end)
	end
	if elementType == "ped" and element and not ui.bulk and findField("model") then
		findField("model"):addChangeHandler(ui.previewPedAnimation)
	end
	if elementType == "editorColShape" and not ui.bulk then
		local shape = findField("type")
		shape:addChangeHandler(updateShapeFields)
		updateShapeFields(shape)
	end
	if element and not ui.bulk then addSelectionLock(element) end
	ui.sizeContent(math.max(nextY, contentHeight))
end
