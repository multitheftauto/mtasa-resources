-- Definitions and map gamemodes both use a pair of single-column lists.
TransferLists = {}

function TransferLists.create(parent, title, top, height)
	local function list(x, label)
		local grid = guiCreateGridList(x, top, 0.3, height, true, parent)
		guiGridListAddColumn(grid, label .. title, 0.8)
		return grid
	end
	local function button(y, label, from, to)
		local function move()
			local row = guiGridListGetSelectedItem(from)
			if row == -1 then return end
			local name = guiGridListGetItemText(from, row, 1)
			guiGridListRemoveRow(from, row)
			guiGridListSetItemText(to, guiGridListAddRow(to), 1, name, false, false)
		end
		local control = guiCreateButton(0.4, y, 0.2, 0.1, label, true, parent)
		addEventHandler("onClientGUIClick", control, move, false)
		addEventHandler("onClientGUIDoubleClick", from, move, false)
	end
	local available = list(0.02, "Available ")
	local added = list(0.68, "Added ")
	button(0.3, "Add", available, added)
	button(0.6, "Remove", added, available)
	return available, added
end

function TransferLists.read(list)
	local items = {}
	for row = 0, guiGridListGetRowCount(list) - 1 do
		local text = guiGridListGetItemText(list, row, 1)
		if text ~= "" then items[#items + 1] = text end
	end
	return items
end

function TransferLists.fill(list, items)
	guiGridListClear(list)
	for _, text in ipairs(items or {}) do
		guiGridListSetItemText(list, guiGridListAddRow(list), 1, text, false, false)
	end
end

local window, available, added
local catalog = {}

local function refreshLists()
	TransferLists.fill(available, catalog.availEDF)
	TransferLists.fill(added, catalog.addedEDF)
end

function showDefinitionsDialog()
	refreshLists()
	setGUIShowing(false)
	guiSetInputEnabled(true)
	setWorldClickEnabled(false)
	guiSetVisible(window, true)
end

local function closeDialog()
	guiSetVisible(window, false)
	setGUIShowing(true)
	guiSetInputEnabled(false)
	setWorldClickEnabled(true)
end

function createDefinitionsDialog()
	window = guiCreateWindow(GUIState.screenX / 2 - 300, GUIState.screenY / 2 - 150, 600, 300, "DEFINITIONS", false)
	guiSetVisible(window, false)
	guiWindowSetSizable(window, false)
	available, added = TransferLists.create(window, "definitions", 0.08, 0.80)
	local ok = guiCreateButton(0.5, 0.89, 0.22857142, 0.062, "OK", true, window)
	local cancel = guiCreateButton(0.780357142, 0.89, 0.22857142, 0.062, "Cancel", true, window)
	addEventHandler("onClientGUIClick", cancel, closeDialog, false)
	addEventHandler("onClientGUIClick", ok, function()
		catalog.availEDF = TransferLists.read(available)
		catalog.addedEDF = TransferLists.read(added)
		triggerServerEvent("reloadEDFDefinitions", localPlayer, catalog)
		closeDialog()
	end, false)
end

addEvent("syncEDFDefinitions", true)
addEventHandler("syncEDFDefinitions", root, function(definitions)
	catalog = definitions
	if window and guiGetVisible(window) then refreshLists() end
end)
