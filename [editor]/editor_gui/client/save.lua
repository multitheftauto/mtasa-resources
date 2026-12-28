local save, loadDialog
local resourceTypes, openMaps = {}, {}
local selectedMap

function restoreSaveDialog()
	guiSetEnabled(save.window, true)
end

local function setDialogVisible(dialog, visible)
	guiSetVisible(dialog.window, visible)
	setGUIShowing(not visible)
	guiSetInputEnabled(visible)
	setWorldClickEnabled(not visible)
end

function closeSaveDialog()
	restoreSaveDialog()
	setDialogVisible(save, false)
	resourceTypes = {}
end

function closeLoadDialog()
	setDialogVisible(loadDialog, false)
	openMaps = {}
end

local function selectedName(list)
	local row = guiGridListGetSelectedItem(list)
	if row ~= -1 then return guiGridListGetItemText(list, row, 1) end
end

local function openMap()
	selectedMap = selectedName(loadDialog.list)
	if not selectedMap then return end
	exports.dialogs:messageBox("Are you sure?", 'Are you sure you want to load map "' .. selectedMap .. '"?\nAny unsaved changes will be lost.', "openCallback", "QUESTION", "YESNO")
end

function openCallback(result)
	if result == "YES" then editor_main.openResource(selectedMap) end
end

local function saveMap()
	local name = guiGetText(save.name)
	if name == "" or not guiGetEnabled(save.window) then return end
	local kind = resourceTypes[name:lower()]
	local question = 'Are you sure you want to save to "' .. name .. '"?'
	if kind == "map" then
		question = 'Are you sure you want to overwrite map "' .. name .. '"? This will cause original map data to be lost.'
	elseif kind then
		exports.dialogs:messageBox("Cannot save", 'Unable to save to "' .. name .. '". You cannot overwrite non-map resources.', false, "ERROR", "OK")
		return
	end
	guiSetEnabled(save.window, false)
	exports.dialogs:messageBox("Are you sure?", question, "saveCallback", "QUESTION", "YESNO")
end

function saveCallback(result)
	if result == "YES" then
		editor_main.saveResource(guiGetText(save.name), guiGetText(save.directory))
	else
		restoreSaveDialog()
	end
end

local function addMap(list, map)
	local row = guiGridListAddRow(list)
	guiGridListSetItemText(list, row, 1, map.name, false, false)
	guiGridListSetItemText(list, row, 2, map.gamemodes, false, false)
	guiGridListSetItemText(list, row, 3, map.version, false, false)
end

local function filterMaps()
	local query = utf8.lower(guiGetText(loadDialog.search))
	guiGridListClear(loadDialog.list)
	for _, map in ipairs(openMaps) do
		if query == "" or utf8.find(utf8.lower(map.name), query, 1, true) then
			addMap(loadDialog.list, map)
		end
	end
end

addEvent("openShowDialog", true)
addEventHandler("openShowDialog", root, function(resources)
	guiSetText(loadDialog.search, "")
	openMaps = resources
	filterMaps()
	setDialogVisible(loadDialog, true)
end)

addEvent("saveAsShowDialog", true)
addEventHandler("saveAsShowDialog", root, function(resources, directory)
	if exports.editor_main:getMode() ~= 2 then exports.editor_main:setMode(2) end
	guiSetText(save.name, "")
	guiSetText(save.directory, type(directory) == "string" and directory:match("^%[([%w_%-]+)%]$") or "")
	guiGridListClear(save.list)
	resourceTypes = {}
	for _, resource in ipairs(resources) do
		local name = resource.name:lower()
		if name == "editor_test" or name == "editor_dump" then
			resourceTypes[name] = "reserved"
		else
			resourceTypes[name] = resource.type
			if resource.type == "map" then addMap(save.list, resource) end
		end
	end
	setDialogVisible(save, true)
	guiBringToFront(save.name)
end)

local function createDialog(action, submit, cancel)
	local window = guiCreateWindow(GUIState.screenX / 2 - 320, GUIState.screenY / 2 - 180, 640, 360, action:upper() .. "...", false)
	local list = guiCreateGridList(0.02, 0.08, 0.98, 0.75, true, window)
	guiGridListAddColumn(list, "Name", 0.4)
	guiGridListAddColumn(list, "Gamemodes", 0.4)
	guiGridListAddColumn(list, "Version", 0.13)
	guiGridListSetSelectionMode(list, 0)
	guiSetVisible(window, false)
	local function button(y, label, handler)
		local control = guiCreateButton(0.780357142, y, 0.22857142, 0.05555555, label, true, window)
		addEventHandler("onClientGUIClick", control, handler, false)
	end
	button(0.85388845, action, submit)
	button(0.919444, "Cancel", cancel)
	addEventHandler("onClientGUIDoubleClick", list, submit, false)
	return {window = window, list = list}
end

function createLoadDialog()
	loadDialog = createDialog("Open", openMap, closeLoadDialog)
	guiWindowSetSizable(loadDialog.window, false)
	loadDialog.search = guiCreateEdit(0.02, 0.87388845, 0.75, 0.08, "", true, loadDialog.window)
	addEventHandler("onClientGUIChanged", loadDialog.search, filterMaps, false)
end

function createSaveDialog()
	save = createDialog("Save", saveMap, closeSaveDialog)
	local function field(x, width, title)
		local label = guiCreateLabel(x, 0.835, width, 0.05555555, title, true, save.window)
		guiLabelSetVerticalAlign(label, "center")
		return guiCreateEdit(x, 0.9, width, 0.08, "", true, save.window)
	end
	save.name = field(0.3, 0.45, "Map Name:")
	save.directory = field(0.02, 0.25, "Output Directory:")
	addEventHandler("onClientGUIClick", save.list, function()
		guiSetText(save.name, selectedName(save.list) or "")
	end, false)
	addEventHandler("onClientGUIAccepted", save.name, saveMap, false)
	addEventHandler("onClientGUIChanged", save.name, function()
		local name = guiGetText(source)
		local clean = name:gsub(" ", "-"):gsub("[^%w-_{}]", "")
		if name ~= clean then guiSetText(source, clean) end
	end, false)
end
