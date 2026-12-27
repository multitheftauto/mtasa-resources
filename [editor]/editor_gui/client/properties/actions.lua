local ui = GUIState.properties
local layout = ui.layout

local menu
local actions = {}

function actions.Clone()
	local element = ui.element
	ui.apply()
	editor_main.doCloneElement(element)
end

function actions.Delete()
	editor_main.destroySelectedElement()
	ui.toggle()
end

function actions.CopyPOS()
	local x, y, z = getElementPosition(ui.element)
	local rx, ry, rz = getElementRotation(ui.element)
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
	guiSetPosition(menu, x + width, y + height - layout.pullout.height, false)
end

function ui.createActions()
	menu = guiCreateGridList(0, 0, layout.pullout.width, layout.pullout.height, false)
	guiGridListAddColumn(menu, "", 0.85)
	for _, text in ipairs(layout.pullout.items) do
		guiGridListSetItemText(menu, guiGridListAddRow(menu), 1, text, false, false)
	end
	guiSetVisible(menu, false)
	addEventHandler("onClientGUIClick", ui.btnPullout, open, false)
end
