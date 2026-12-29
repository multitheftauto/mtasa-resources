local ui = GUIState.properties
local menuWidth, menuHeight = 120, 70

local menu
local actions = {}

function actions.Clone()
	local element = ui.element
	if ui.apply() ~= false then editor_main.doCloneElement(element) end
end

function actions.Delete()
	ui.restorePreview()
	editor_main.destroySelectedElement()
	ui.toggle()
end

function actions.CopyPOS()
	local x, y, z = edf.edfGetElementPosition(ui.element)
	local rx, ry, rz = edf.edfGetElementRotation(ui.element)
	if not x or not rx then return outputMessage("This element has no position to copy.", 255, 0, 0) end
	local position = table.concat({x, y, z, rx, ry, rz}, ",")
	setClipboard(position)
	outputChatBox("Position " .. position .. " copied to clipboard")
end

local function click(button, state)
	if state == "up" then return end
	if source ~= menu then return ui.hideActions() end
	local row = guiGridListGetSelectedItem(menu)
	if row == -1 then return end
	local action = actions[guiGridListGetItemText(menu, row, 1)]
	ui.hideActions()
	if action then action() end
end

function ui.hideActions()
	if not guiGetVisible(menu) then return end
	removeEventHandler("onClientGUIWorldClick", root, click)
	guiSetEnabled(ui.btnPullout, true)
	guiSetVisible(menu, false)
	guiGridListSetSelectedItem(menu, -1, -1)
end

local function open()
	if guiGetVisible(menu) or not ui.element then return end
	guiSetEnabled(ui.btnPullout, false)
	guiSetVisible(menu, true)
	addEventHandler("onClientGUIWorldClick", root, click)
	local x, y = guiGetPosition(ui.window, false)
	local width, height = guiGetSize(ui.window, false)
	guiSetPosition(menu, x + width, y + height - menuHeight, false)
end

function ui.createActions()
	menu = guiCreateGridList(0, 0, menuWidth, menuHeight, false)
	guiGridListAddColumn(menu, "", 0.85)
	for _, text in ipairs({"Clone", "Delete", "CopyPOS"}) do
		guiGridListSetItemText(menu, guiGridListAddRow(menu), 1, text, false, false)
	end
	guiSetVisible(menu, false)
	addEventHandler("onClientGUIClick", ui.btnPullout, open, false)
end
