local ui = GUIState.properties

local waitingForRelease = false
local typeLabels = {building = "Building", editorSound = "3D sound", editorLight = "Light", editorSearchLight = "Searchlight"}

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
end

function ui.confirm()
	if waitingForRelease or not ui.open then return end
	if ui.changed then ui.apply() else ui.close() end
end

local pendingConversion

function ui.convertElement(button)
	if button ~= "left" or not ui.open or waitingForRelease or ui.bulk or ui.creating then return end
	if ui.elementType == "building" then return ui.apply(true) end
	if ui.elementType ~= "object" then return end
	pendingConversion = ui.element
	exports.dialogs:messageBox("Convert to building?",
		"Buildings lose object-only settings such as scale, textures, transparency and movement. You can undo the conversion. Continue?",
		"convertBuildingCallback", "QUESTION", "YESNO")
end

function convertBuildingCallback(result)
	local element = pendingConversion
	pendingConversion = nil
	if result == "YES" and ui.open and element and element == ui.element then ui.apply(true) end
end

function ui.close()
	if not ui.open then return end
	pendingConversion = nil
	ui.open = false
	guiSetInputEnabled(false)
	guiSetVisible(ui.window, false)
	if waitingForRelease then
		removeEventHandler("onClientClick", root, enableOK)
		waitingForRelease = false
	end
	if not ui.bulk and isElement(ui.element) then
		removeEventHandler("onClientElementDataChange", ui.element, updateID)
	end
	ui.hideActions()
	ui.stopTooltips()
	ui.clearControls()
	ui.creation, ui.bulk = nil, nil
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
		if control.label == shortcut then
			control:focus()
			control:addChangeHandler(function(changed)
				if ui.apply() == false then return end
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
function openPropertiesBox(element, resourceName, shortcut, parameters, attach, creationShortcut)
	if ui.open then return false end
	local bulk = isElement(element) and editor_main.getGroupPropertyFields()
	if bulk then
		bulk.elements = editor_main.getSelectedElements()
		if element ~= bulk.elements[1] or not next(bulk.fields) then
			outputMessage("This selection has no shared editable properties.", 255, 180, 0)
			return false
		end
	end
	GUIState.tutorial.advance("properties")
	closeCurrentBrowser()
	editor_main.suspend(true, "properties")
	editor_main.showCursor(true)

	ui.bulk = bulk
	ui.changed = nil
	ui.creating = type(element) == "string" and type(resourceName) == "string"
	if bulk then
		ui.element = element
		ui.elementType = getElementType(element)
		for _, member in ipairs(bulk.elements) do
			if getElementType(member) ~= ui.elementType then ui.elementType = "Multiple types" break end
		end
		guiSetText(ui.window, "PROPERTIES: " .. #bulk.elements .. " selected")
	elseif ui.creating then
		ui.elementType, ui.resourceName = element, resourceName
		ui.creation = {parameters = parameters or {}, attach = attach ~= false, shortcut = creationShortcut}
		if element == "editorSound" then ui.seedSound(ui.creation.parameters) end
		guiSetText(ui.window, "NEW ELEMENT: " .. (typeLabels[element] or element))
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
	guiSetText(ui.typeLabel, typeLabels[ui.elementType] or ui.elementType)
	local single = not ui.creating and not bulk
	guiSetVisible(ui.bulkHint, bulk ~= false and bulk ~= nil)
	guiSetVisible(ui.convert, single and (ui.elementType == "object" or ui.elementType == "building"))
	guiSetText(ui.convert, ui.elementType == "object" and "Convert to building" or "Convert to object")
	guiSetVisible(ui.id, single)
	guiSetVisible(ui.idLabel, single)
	guiSetVisible(ui.btnPullout, single)
	guiSetVisible(ui.btnCopyLua, single and ui.canCopyLua(ui.elementType))
	guiSetVisible(ui.parentLabel, single)
	for _, widget in pairs(ui.parent.GUI) do guiSetVisible(widget, single) end
	ui.buildFields(ui.elementType, ui.resourceName)
	ui.setChanged(not single)

	waitingForRelease = getKeyState("mouse1")
	if waitingForRelease then
		addEventHandler("onClientClick", root, enableOK)
	end
	ui.startTooltips()
	guiSetInputEnabled(true)
	guiSetVisible(ui.window, true)
	ui.open = true
	if ui.creating and element == "editorSound" then ui.browseSounds() end
	if shortcut and not bulk then focusShortcut(element, shortcut) end
end
