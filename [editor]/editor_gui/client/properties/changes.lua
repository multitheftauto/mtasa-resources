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

function ui.cancel()
	for _, control in ipairs(ui.controls) do
		local previous = ui.previous[control]
		if not equal(control:getValue(), previous) then
			control:setValue(previous)
		end
	end
	ui.toggle()
end

local function createElementFromFields()
	local elementType, resource = ui.elementType, ui.resourceName
	local parameters = {}
	for _, control in ipairs(ui.controls) do
		parameters[control:getDataField()] = control:getValue()
	end
	ui.close()
	if triggerEvent("onClientElementPreCreate", root, elementType, resource, parameters, false) then
		triggerServerEvent("doCreateElement", localPlayer, elementType, resource, parameters, true)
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

	local parent = getElementData(element, "me:parent")
	if not parent or getElementType(parent) == "map" then parent = nil end
	local newParent = ui.parent:getValue()
	if newParent ~= parent then
		before.parent, after.parent = parent, newParent
	end
end

local function setSyncing(active)
	for _, widget in ipairs({ui.btnOK, ui.btnCancel, ui.btnApply, ui.pane}) do
		guiSetProperty(widget, "Disabled", active and "True" or "False")
	end
end

function ui.apply()
	if ui.creating then return createElementFromFields() end
	local element = ui.element
	local before, after = {}, {}
	readHeader(element, before, after)
	setSyncing(true)
	for _, control in ipairs(ui.controls) do
		local field = control:getDataField()
		local value = control:getValue()
		local previous = ui.previous[control]
		if field ~= "locked" and not equal(value, previous) then
			before[field], after[field] = previous, value
		end
	end

	-- Send a single history entry for all fields changed in this dialog.
	if not isElementLocal(element) then
		triggerServerEvent("syncProperties", localPlayer, before, after, element)
	else
		outputDebugString("Cannot sync properties for local element.")
	end
	setSyncing(false)
	ui.toggle()
end
