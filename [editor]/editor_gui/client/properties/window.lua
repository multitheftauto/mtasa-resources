local ui = GUIState.properties
local layout = ui.layout

local function resize()
	local width, height = guiGetSize(ui.window, false)
	local bottom = height - layout.padding.bottom
	local paneWidth = guiGetSize(ui.pane, false)
	guiSetSize(ui.pane, paneWidth, bottom - layout.button.height - layout.scrollbarThumbSize + 2, false)
	guiSetPosition(ui.line, layout.padding.left, bottom - 8, false)
	guiSetPosition(ui.btnApply, layout.padding.left, bottom, false)
	guiSetPosition(ui.btnOK, layout.padding.left, bottom, false)
	guiSetPosition(ui.btnCancel, layout.padding.left + layout.button.width + 10, bottom, false)
	guiSetPosition(ui.btnPullout, width - layout.pulloutButton.width - layout.padding.right, bottom, false)
end

function ui.caption(text, y, height)
	local label = guiCreateLabel(layout.padding.left, y, layout.label.width, height, text, false, ui.pane)
	guiLabelSetVerticalAlign(label, "center")
	guiLabelSetColor(label, layout.label.R, layout.label.G, layout.label.B)
	return label
end

function ui.setChanged(changed)
	if ui.changed == changed then return end
	ui.changed = changed
	guiSetVisible(ui.btnApply, changed)
	guiSetVisible(ui.btnCancel, changed and not ui.creating)
	guiSetVisible(ui.btnOK, not changed)
end

local function markChanged()
	ui.setChanged(true)
end

local function createHeader()
	local top = layout.padding.top
	local height = layout.label.height
	local x, width = layout.control.x, layout.control.width
	ui.caption("type", top, height)
	ui.typeLabel = guiCreateLabel(x, top, width, height, "", false, ui.pane)
	guiLabelSetVerticalAlign(ui.typeLabel, "center")

	ui.idLabel = ui.caption("ID", top + height, height)
	ui.id = guiCreateEdit(x, top + height, width, height, "", false, ui.pane)
	addEventHandler("onClientGUIChanged", ui.id, markChanged, false)

	local parentY = top + height * 2
	ui.parentLabel = ui.caption("parent", parentY, editingControl.element.default.height)
	ui.parent = editingControl.element:create{
		x = x, y = parentY, width = width, relative = false, parent = ui.pane,
	}
	ui.parent:addChangeHandler(markChanged)
	ui.createTooltips()
end

local function createFooter()
	local line = layout.line
	ui.line = guiCreateStaticImage(line.x, line.y, line.width, line.height, "client/images/line.png", false, ui.window)

	local left = layout.padding.left
	local bottom = layout.window.height - layout.padding.bottom
	local button = layout.button
	local pullout = layout.pulloutButton
	-- The tutorial uses these button handles directly.
	ui.btnApply = guiCreateButton(left, bottom, button.width, button.height, "OK", false, ui.window)
	ui.btnOK = guiCreateButton(left, bottom, button.width, button.height, "OK", false, ui.window)
	ui.btnCancel = guiCreateButton(left + button.width + 10, bottom, button.width, button.height, "Cancel", false, ui.window)
	ui.btnPullout = guiCreateButton(layout.window.width - pullout.width - layout.padding.right, bottom,
		pullout.width, pullout.height, ">", false, ui.window)
	ui.createActions()
end

function createPropertiesBox()
	local window, pane = layout.window, layout.pane
	local _, screenHeight = guiGetScreenSize()
	ui.window = guiCreateWindow(window.x, window.y, window.width, window.height, "PROPERTIES", false)
	guiSetProperty(ui.window, "AbsoluteMinSize", "w:" .. window.width .. " h:" .. window.height)
	guiSetProperty(ui.window, "AbsoluteMaxSize", "w:" .. window.width .. " h:" .. screenHeight)
	guiSetVisible(ui.window, false)

	ui.pane = guiCreateScrollPane(pane.x, pane.y, pane.width, pane.height, false, ui.window)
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
