local ui = GUIState.properties

local function equal(a, b)
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then return false end
	for key, value in pairs(a) do
		if not equal(value, b[key]) then return false end
	end
	for key in pairs(b) do
		if a[key] == nil then return false end
	end
	return true
end

ui.equalValues = equal

function ui.restorePreview()
	for _, control in ipairs(ui.controls) do
		local previous = control.originalValue
		if not control.validDirection and not control.scaleShortcut and not equal(control:getValue(), previous) then
			control:setValue(previous)
		end
	end
end

function ui.cancel()
	if ui.creating or ui.bulk then return ui.close() end
	ui.restorePreview()
	ui.toggle()
end

local function createElementFromFields()
	local elementType, resource = ui.elementType, ui.resourceName
	local parameters, attach, shortcut = ui.creation.parameters, ui.creation.attach, ui.creation.shortcut
	for _, control in ipairs(ui.controls) do
		if control.datafield then parameters[control.datafield] = control:getValue() end
	end
	ui.writeAnimation(parameters)
	ui.close()
	if triggerEvent("onClientElementPreCreate", root, elementType, resource, parameters, attach, shortcut) then
		triggerServerEvent("doCreateElement", localPlayer, elementType, resource, parameters, attach, shortcut)
	end
end

local function readHeader(element, before, after)
	local id = guiGetText(ui.id)
	if id ~= "" and getElementByID(id) then
		guiSetText(ui.id, getElementID(element))
	else
		before.id, after.id = getElementID(element), id
		guiSetText(ui.window, "PROPERTIES: " .. id)
	end

	local parent = ui.getParent(element)
	local newParent = ui.parent:getValue()
	if newParent ~= ui.parent.originalValue and newParent ~= parent then
		before.parent, after.parent = parent, newParent
	end
end

local function applyBulk()
	local patch = {}
	ui.writeAnimation(patch)
	for _, control in ipairs(ui.controls) do
		if guiCheckBoxGetSelected(control.caption) then
			local value = control:getValue()
			if value == nil then
				outputMessage("Enter a value for " .. control.label .. ".", 255, 0, 0)
				return false
			end
			patch[control.datafield] = value
		end
	end
	if ui.elementType == "object" and patch.scale and ui.bulk.fields.scaleX then
		for _, axis in ipairs({"scaleX", "scaleY", "scaleZ"}) do
			patch[axis] = patch[axis] or patch.scale
		end
		patch.scale = nil
	end
	if next(patch) then
		local ok, message = editor_main.applyGroupProperties(ui.bulk.id, patch)
		if not ok then
			outputMessage(message or "Unable to apply these properties.", 255, 0, 0)
			return false
		end
	end
	ui.close()
end

function ui.apply(convert)
	if ui.elementType == "editorSound" then
		for _, control in ipairs(ui.controls) do
			if control.datafield == "speed" and (not ui.bulk or guiCheckBoxGetSelected(control.caption))
				and not ui.validSoundSpeed(control:getValue()) then
				outputMessage("Enter a sound speed greater than zero.", 255, 180, 0)
				return false
			end
		end
	end
	if ui.elementType == "water" then
		for _, control in ipairs(ui.controls) do
			if (control.datafield == "sizeX" or control.datafield == "sizeY") and (not ui.bulk or guiCheckBoxGetSelected(control.caption)) then
				local size = tonumber(control:getValue())
				if not size or size < 2 or size > 5996 or size % 2 ~= 0 then
					outputMessage("Water sizes must be even numbers from 2 to 5996.", 255, 0, 0)
					return false
				end
			end
		end
	end
	if ui.elementType == "editorColPolygon" then
		local limits = {}
		for _, control in ipairs(ui.controls) do
			local key = control.datafield
			if (key == "minZ" or key == "maxZ") and (not ui.bulk or guiCheckBoxGetSelected(control.caption)) then
				limits[key] = control:getValue()
			end
		end
		for _, element in ipairs(ui.bulk and ui.bulk.elements or {ui.element}) do
			local ok, message = editor_main.validatePolygonHeights(element, limits)
			if not ok then
				outputMessage(message, 255, 0, 0)
				return false
			end
		end
	end
	if ui.bulk then return applyBulk() end
	for _, control in ipairs(ui.controls) do
		if control.numeric and control:getValue() == nil and (control.required or control.originalValue ~= nil
			or guiGetText(control.GUI.editField) ~= "") then
			outputMessage("Invalid number for " .. control.label .. ".", 255, 0, 0)
			return false
		end
		if (ui.elementType == "building" or convert) and control.datafield == "position" then
			local pos = control:getValue()
			if ui.validCoordinates(pos) and (math.abs(pos[1]) > 3000 or math.abs(pos[2]) > 3000) then
				outputMessage("Building X and Y must be between -3000 and 3000.", 255, 0, 0)
				return false
			end
		end
		if control.validDirection and not control:validDirection() then
			outputMessage("Enter a non-zero spotlight direction.", 255, 128, 0)
			return false
		end
		if control.name == "coord3d" and not ui.validCoordinates(control:getValue()) then
			outputMessage("Invalid coordinates for " .. control.label .. ".", 255, 0, 0)
			return false
		end
	end
	if ui.creating then return createElementFromFields() end
	local element = ui.element
	local before, after = {}, {}
	readHeader(element, before, after)
	ui.writeAnimation(after, before)
	for _, control in ipairs(ui.controls) do
		local field = control.datafield
		local value = control:getValue()
		local previous = control.originalValue
		if field and not control.scaleShortcut and not equal(value, previous) then
			before[field], after[field] = previous, value
		end
	end

	-- Send a single history entry for all fields changed in this dialog.
	if not isElementLocal(element) then
		if ui.textureEdit and ui.textureEdit.model ~= getElementModel(element) then
			outputMessage("Reopen Textures to review the new model before applying.", 255, 0, 0)
			return false
		end
		if convert then
			-- Finish movement before replacing the element, keeping its lock for the request.
			if editor_main.getSelectedElement() ~= element or not editor_main.dropElement(false) then return false end
			triggerServerEvent("syncProperties", localPlayer, before, after, element, ui.textureEdit, true)
			ui.close()
			return
		end
		triggerServerEvent("syncProperties", localPlayer, before, after, element, ui.textureEdit)
	else
		outputDebugString("Cannot sync properties for local element.")
	end
	ui.toggle()
end
