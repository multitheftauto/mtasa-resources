local ui = GUIState.properties
local width, height = 330, 450
local left, top, bottom = 10, 25, 30
local labelWidth, labelHeight = 80, 23
local buttonWidth, buttonHeight, pulloutWidth = 80, 20, 27
local scrollbar = 20
local paneWidth = width - scrollbar
local fieldX = left + labelWidth
local fieldWidth = paneWidth - fieldX - scrollbar
local parentY = top + labelHeight * 2

ui.firstFieldY = parentY + editingControl.element.default.height

local function resize()
	local w, h = guiGetSize(ui.window, false)
	local y = h - bottom
	guiSetSize(ui.pane, paneWidth, y - buttonHeight - scrollbar + 2, false)
	guiSetPosition(ui.line, left, y - 8, false)
	guiSetPosition(ui.btnOK, left, y, false)
	guiSetPosition(ui.btnCancel, left + buttonWidth + 10, y, false)
	guiSetPosition(ui.btnCopyLua, left + 2 * (buttonWidth + 10), y, false)
	guiSetPosition(ui.btnPullout, w - pulloutWidth, y, false)
end

function ui.caption(text, y, h)
	local label = guiCreateLabel(left, y, labelWidth, h, text, false, ui.pane)
	guiLabelSetVerticalAlign(label, "center")
	return label
end

function ui.fieldOptions(y)
	return {x = fieldX, y = y, width = fieldWidth, relative = false, parent = ui.pane}
end

function ui.sizeContent(contentHeight)
	guiSetProperty(ui.pane, "ContentArea", string.format("l:%.06f t:%.06f r:%.06f b:%.06f",
		left, top, paneWidth, contentHeight))
end

function ui.setChanged(changed)
	if ui.changed == changed then return end
	ui.changed = changed
	guiSetVisible(ui.btnCancel, changed)
end

local function markChanged()
	ui.setChanged(true)
end

local function createHeader()
	ui.caption("type", top, labelHeight)
	ui.typeLabel = guiCreateLabel(fieldX, top, fieldWidth, labelHeight, "", false, ui.pane)
	guiLabelSetVerticalAlign(ui.typeLabel, "center")
	ui.convert = guiCreateButton(fieldX + 62, top, fieldWidth - 62, labelHeight - 2, "", false, ui.pane)
	addEventHandler("onClientGUIClick", ui.convert, ui.convertElement, false)
	ui.bulkHint = guiCreateLabel(left, top + labelHeight, paneWidth - 2 * left, 43,
		"Only checked properties will be applied.\nMixed fields show the primary value.", false, ui.pane)
	ui.idLabel = ui.caption("ID", top + labelHeight, labelHeight)
	ui.id = guiCreateEdit(fieldX, top + labelHeight, fieldWidth, labelHeight, "", false, ui.pane)
	addEventHandler("onClientGUIChanged", ui.id, markChanged, false)
	ui.parentLabel = ui.caption("parent", parentY, editingControl.element.default.height)
	ui.parent = editingControl.element:create(ui.fieldOptions(parentY))
	ui.parent:addChangeHandler(markChanged)
end

local function createFooter()
	ui.line = guiCreateStaticImage(0, 0, width - left / 2, 1, "client/images/line.png", false, ui.window)
	ui.btnOK = guiCreateButton(0, 0, buttonWidth, buttonHeight, "OK", false, ui.window)
	ui.btnCancel = guiCreateButton(0, 0, buttonWidth, buttonHeight, "Cancel", false, ui.window)
	ui.btnCopyLua = guiCreateButton(0, 0, buttonWidth, buttonHeight, "Copy Lua", false, ui.window)
	addEventHandler("onClientGUIClick", ui.btnCopyLua, ui.copyLua, false)
	ui.btnPullout = guiCreateButton(0, 0, pulloutWidth, buttonHeight, ">", false, ui.window)
	addEventHandler("onClientGUIClick", ui.btnOK, ui.confirm, false)
	addEventHandler("onClientGUIClick", ui.btnCancel, ui.cancel, false)
	ui.createActions()
	resize()
end

function createPropertiesBox()
	ui.window = guiCreateWindow(50, 100, width, height, "PROPERTIES", false)
	guiSetProperty(ui.window, "AbsoluteMinSize", "w:" .. width .. " h:" .. height)
	guiSetProperty(ui.window, "AbsoluteMaxSize", "w:" .. width .. " h:" .. GUIState.screenY)
	guiSetVisible(ui.window, false)
	ui.pane = guiCreateScrollPane(0, scrollbar, paneWidth, height, false, ui.window)
	guiScrollPaneSetScrollBars(ui.pane, false, true)
	guiSetProperty(ui.pane, "ContentPaneAutoSized", "False")
	guiSetProperty(ui.pane, "VertStepSize", "0.15")
	createHeader()
	createFooter()

	addEventHandler("onClientGUISize", ui.window, resize, false)
	addEventHandler("onClientControlBrowserLaunch", ui.pane, function()
		guiSetVisible(ui.window, false)
	end)
	addEventHandler("onClientControlBrowserClose", ui.pane, function()
		if ui.open then
			guiSetVisible(ui.window, true)
			guiSetInputEnabled(true)
		end
	end)
	bindControl("properties_toggle", "down", ui.toggle)
end
