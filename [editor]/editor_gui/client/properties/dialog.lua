local ui = GUIState.properties

local waitingForRelease = false

local function updateID(key)
	if key ~= "me:ID" then return end
	local id = getElementData(ui.element, "me:ID")
	guiSetText(ui.id, id)
	guiSetText(ui.window, "PROPERTIES: " .. id)
end

-- Opening the dialog under a held mouse button must not immediately press OK.
local function enableOK(button, state)
	if button ~= "left" or state ~= "up" then return end
	removeEventHandler("onClientClick", root, enableOK)
	waitingForRelease = false
	addEventHandler("onClientGUIClick", ui.btnOK, ui.toggle, false)
end

function ui.close()
	if not ui.open then return end
	ui.open = false
	guiSetInputEnabled(false)
	guiSetVisible(ui.window, false)
	if waitingForRelease then
		removeEventHandler("onClientClick", root, enableOK)
		waitingForRelease = false
	else
		removeEventHandler("onClientGUIClick", ui.btnOK, ui.toggle)
	end
	removeEventHandler("onClientGUIClick", ui.btnCancel, ui.cancel)
	removeEventHandler("onClientGUIClick", ui.btnApply, ui.apply)
	if isElement(ui.element) then
		removeEventHandler("onClientElementDataChange", ui.element, updateID)
	end
	ui.hideActions()
	ui.stopTooltips()
	ui.clearControls()
	ui.element, ui.elementType, ui.resourceName, ui.creating = nil, nil, nil, false
	editor_main.showCursor(false)
	editor_main.resume()
end

function ui.toggle(hold)
	if ui.open then
		ui.close()
		if not hold then editor_main.dropElement() end
	else
		local element = editor_main.getSelectedElement()
		if element then openPropertiesBox(element) end
	end
end

local function focusShortcut(element, shortcut)
	for _, control in ipairs(ui.controls) do
		if control:getLabel() == shortcut then
			control:focus()
			control:addChangeHandler(ui.apply)
			control:addChangeHandler(function(changed)
				if changed.cancelled then
					triggerServerEvent("doDestroyElement", element, true)
				else
					editor_main.selectElement(element, 1)
				end
			end)
			return
		end
	end
end

-- The exported creation form receives a type and resource instead of an element.
function openPropertiesBox(element, resourceName, shortcut)
	if ui.open then return false end
	if GUIState.tutorial.flags.detectPropertiesBox then tutorialNext() end
	closeCurrentBrowser()
	editor_main.suspend(true)
	editor_main.showCursor(true)

	ui.changed = nil
	ui.creating = type(element) == "string" and type(resourceName) == "string"
	if ui.creating then
		ui.elementType, ui.resourceName = element, resourceName
		guiSetText(ui.window, "NEW ELEMENT: " .. element)
	else
		ui.element = element
		ui.elementType = getElementType(element)
		ui.resourceName = getResourceName(edf.edfGetCreatorResource(element))
		local id = getElementID(element)
		if type(id) ~= "string" then id = "false" end
		guiSetText(ui.window, "PROPERTIES: " .. id)
		guiSetText(ui.id, id)
		addEventHandler("onClientElementDataChange", element, updateID)
	end
	guiSetText(ui.typeLabel, ui.elementType)
	guiSetVisible(ui.id, not ui.creating)
	guiSetVisible(ui.idLabel, not ui.creating)
	guiSetVisible(ui.btnPullout, not ui.creating)
	ui.buildFields(ui.elementType, ui.resourceName)
	ui.setChanged(ui.creating)

	waitingForRelease = getKeyState("mouse1")
	if waitingForRelease then
		addEventHandler("onClientClick", root, enableOK)
	else
		addEventHandler("onClientGUIClick", ui.btnOK, ui.toggle, false)
	end
	addEventHandler("onClientGUIClick", ui.btnCancel, ui.cancel, false)
	addEventHandler("onClientGUIClick", ui.btnApply, ui.apply, false)
	ui.startTooltips()
	guiSetInputEnabled(true)
	guiSetVisible(ui.window, true)
	ui.open = true
	if shortcut then focusShortcut(element, shortcut) end
end
