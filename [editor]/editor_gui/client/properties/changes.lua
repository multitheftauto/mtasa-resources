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

function ui.restorePreview()
	for _, control in ipairs(ui.controls) do
		local previous = control.originalValue
		if not equal(control:getValue(), previous) then
			control:setValue(previous)
		end
	end
end

function ui.cancel()
	if ui.creating then return ui.close() end
	ui.restorePreview()
	ui.toggle()
end

local function createElementFromFields()
	local elementType, resource = ui.elementType, ui.resourceName
	local parameters, attach, shortcut = ui.creation.parameters, ui.creation.attach, ui.creation.shortcut
	for _, control in ipairs(ui.controls) do
		parameters[control.datafield] = control:getValue()
	end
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

function ui.apply()
	for _, control in ipairs(ui.controls) do
		if control.numeric and control:getValue() == nil and (control.required or control.originalValue ~= nil
			or guiGetText(control.GUI.editField) ~= "") then
			outputMessage("Invalid number for " .. control.label .. ".", 255, 0, 0)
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
	for _, control in ipairs(ui.controls) do
		local field = control.datafield
		local value = control:getValue()
		local previous = control.originalValue
		if field and not equal(value, previous) then
			before[field], after[field] = previous, value
		end
	end

	-- Send a single history entry for all fields changed in this dialog.
	if not isElementLocal(element) then
		triggerServerEvent("syncProperties", localPlayer, before, after, element)
	else
		outputDebugString("Cannot sync properties for local element.")
	end
	ui.toggle()
end
