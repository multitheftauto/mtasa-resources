local toolbar = GUIState.toolbar

local function toggleBrowser(element, resource)
	if isCurrentBrowserShowing() then
		closeCurrentBrowser()
	elseif element then
		showCurrentBrowser(false, false, element, resource)
	else
		showCurrentBrowser()
	end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	bindControl("currentelements_toggle", "down", function()
		local browser = GUIState.currentElements
		if isCurrentBrowserShowing() then
			local restore = browser.returnToFreecam
			closeCurrentBrowser()
			if restore then editor_main.setMode(1) end
		else
			if editor_main.getMode() == 1 then
				browser.returnToFreecam = editor_main.setMode(2)
			end
			showCurrentBrowser()
		end
	end)
end)

local function clickElement(item, button)
	if button == "left" then
		exports.editor_main:doCreateElement(item.elementName, item.resource, false, true, item.shortcut)
	elseif button == "middle" then
		exports.editor_main:doCreateElement(item.elementName, item.resource)
	elseif button == "right" then
		toggleBrowser(item.elementName, item.resource)
	end
end

function newCallback(result)
	if result == "YES" then editor_main.newResource() end
	guiSetInputEnabled(false)
end

local function history(event)
	if editor_main.getSelectedElement() then
		if #editor_main.getSelectedElements() > 1 then
			return editor_main.dropElement(true, false, event == "doUndo" and "undo" or "redo")
		end
		return playEditorSound(32)
	end
	triggerServerEvent(event, localPlayer)
end

local actions = {
	new = function()
		guiSetInputEnabled(true)
		exports.dialogs:messageBox("New", "Are you sure you want to create a new map? Any unsaved data will be lost.", "newCallback", "QUESTION", "YESNO")
	end,
	open = function() triggerServerEvent("loadsave_getResources", localPlayer, "open") end,
	save = function() triggerServerEvent("quickSaveResource", localPlayer) end,
	["save as"] = function() triggerServerEvent("loadsave_getResources", localPlayer, "saveAs") end,
	options = function() Options.open() end,
	undo = function() history("doUndo") end,
	redo = function() history("doRedo") end,
	locations = function()
		guiSetInputEnabled(true)
		guiSetVisible(GUIState.locationsWindow, true)
	end,
	["current elements"] = toggleBrowser,
	["map settings"] = function() showMapSettings() end,
	definitions = function() showDefinitionsDialog() end,
	test = function() testShowDialog() end,
}

function buttonClicked(button, state)
	if state ~= "up" or source ~= toolbar.currentButton or source ~= guiGetMouseOverElement() then return end
	local tutorial = GUIState.tutorial
	if tutorial.block and (source ~= tutorial.block or button ~= "left") then return end
	local item = toolbar.icons[source]
	playEditorSound(41)
	if item.resource then return clickElement(item, button) end

	local name = item.name
	if name == "new" or name == "open" or name == "save" or name == "save as" then editor_main.dropElement() end
	actions[name]()
	if tutorial.block then tutorial.advance(name) end
end
