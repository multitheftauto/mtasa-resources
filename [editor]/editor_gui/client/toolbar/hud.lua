local toolbar = GUIState.toolbar
local browser = GUIState.currentElements.gui
local restoreBrowser = false

function toggleHUDShowing()
	setGUIShowing(not toolbar.visible)
	setPlayerHudComponentVisible("radar", toolbar.visible)
	showChat(toolbar.visible)
end

function setGUIShowing(state)
	local changed = toolbar.visible ~= state
	toolbar.visible = state
	if not toolbar.selected then return end

	for icon, item in pairs(toolbar.icons) do
		guiSetVisible(icon, state and (not item.resource or item.resource == toolbar.resource))
	end
	guiSetVisible(toolbar.selectedResourceText, state)
	guiSetVisible(toolbar.selectedResourceShadow, state)
	if not state then
		hideHighlighter()
		if changed then
			restoreBrowser = guiGetVisible(browser.browser)
			closeCurrentBrowser()
		end
	elseif changed and restoreBrowser then
		restoreBrowser = false
		showCurrentBrowser(false, false, false, false, false, true)
	end
end

function setHUDAlpha(level)
	if not level then return false end
	toolbar.alpha = level
	if not toolbar.selected then return true end
	local success = true
	for icon in pairs(toolbar.icons) do
		if not guiSetAlpha(icon, level) then success = false end
	end
	guiSetAlpha(toolbar.selected, level)
	guiSetAlpha(toolbar.selectedResourceText, level)
	guiSetAlpha(toolbar.selectedResourceShadow, level)
	return success
end

addEvent("onFreecamMode")
addEvent("onCursorMode")
addEventHandler("onFreecamMode", root, function()
	setHUDAlpha(0.2)
	if toolbar.selected then hideHighlighter() end
end)
addEventHandler("onCursorMode", root, function() setHUDAlpha(1) end)

local screenX, screenY = GUIState.screenX, GUIState.screenY
local scale = math.max(1, math.min(1.4, screenY / 900))
local rowHeight = math.ceil(20 * scale)
local panelWidth = math.ceil(268 * scale)
local right = screenX - 16
local left = right - panelWidth
local background, ink = tocolor(12, 18, 25, 215), tocolor(238, 243, 248)
local accent, yellow = tocolor(111, 236, 171), tocolor(255, 225, 90)
local rows, title, pivot, suspended

local function drawMultiEdit()
	if not toolbar.visible or suspended then return end
	local bottom = screenY - GUIState.layout.iconSize - 16
	local top = bottom - (#rows + 1) * rowHeight - 16
	dxDrawRectangle(left, top, panelWidth, bottom - top, background)
	dxDrawRectangle(left, top, 3, bottom - top, accent)
	local y = top + 6
	dxDrawText(title, left + 13, y, right, y + rowHeight, ink, scale, "default-bold", "left", "center")
	if pivot then
		dxDrawText(pivot, left, y, right - 12, y + rowHeight, yellow, scale, "default-bold", "right", "center")
	end
	y = y + rowHeight + 4
	for _, row in ipairs(rows) do
		dxDrawText(row[1], left + 13, y, right, y + rowHeight, accent, scale, "default-bold", "left", "center")
		dxDrawText(row[2], left, y, right - 12, y + rowHeight, ink, scale, "default", "right", "center")
		y = y + rowHeight
	end
end

addEventHandler("onEditorSuspended", root, function() suspended = true end)
addEventHandler("onEditorResumed", root, function() suspended = false end)
local function modifier(first, second)
	if first == "lctrl" and second == "rctrl" then return "Ctrl" end
	if first == "lshift" and second == "rshift" then return "Shift" end
	if first == "-" then return second:upper() end
	if second == "-" or first == second then return first:upper() end
	return first:upper() .. "/" .. second:upper()
end

local function wheel(up, down)
	if up == "mouse_wheel_up" and down == "mouse_wheel_down" then return "Wheel" end
	return up:upper() .. " / " .. down:upper()
end

addEvent("onEditorSelectionChanged")
addEventHandler("onEditorSelectionChanged", localPlayer, function(count, pivotMode, placing)
	if rows then removeEventHandler("onClientRender", root, drawMultiEdit) end
	rows, pivot = nil, nil
	local mode = sx_getOptionData("multiSelectHelp")
	if count == 0 or mode == "Off" or (mode == "Compact" and count == 1) then return end

	title = "Multi-edit   ·   " .. count .. " selected"
	if count > 1 then pivot = "Pivot: " .. pivotMode end
	rows = {}
	addEventHandler("onClientRender", root, drawMultiEdit)
	if mode == "Compact" then return end

	local keys = exports.editor_main:getControls(true)
	local select = modifier(keys.multi_select_modifier, keys.multi_select_alt)
	local click = keys.select_target_keyboard == "mouse1" and "Click" or keys.select_target_keyboard:upper()
	rows[1] = {select .. " + " .. click, "Add or remove"}
	if count > 1 then
		local rotate = modifier(keys.mod_rotate, keys.mod_rotate_local)
		local clone = modifier(keys.clone_drop_modifier, keys.clone_drop_alt)
		local history = modifier(keys.history_modifier, keys.history_alt)
		rows[2] = {keys.toggle_group_pivot:upper(), "Switch pivot"}
		if placing then
			rows[3] = {"Mouse", "Move"}
			rows[4] = {wheel(keys.zoom_out, keys.zoom_in), "Adjust distance"}
			rows[5] = {rotate .. " + " .. wheel(keys.quick_rotate_increase, keys.quick_rotate_decrease), "Rotate"}
			rows[6] = {keys.drop_selected_element:upper(), "Drop"}
		else
			rows[3] = {click, "Set primary"}
			local arrows = keys.element_move_left == "arrow_l" and keys.element_move_right == "arrow_r"
				and keys.element_move_forward == "arrow_u" and keys.element_move_backward == "arrow_d"
				and keys.element_move_upwards == "pgup" and keys.element_move_downwards == "pgdn"
			rows[4] = {arrows and "Arrows / PgUp / PgDn" or "Movement keys", "Move"}
			rows[5] = {rotate .. " + move keys", "Rotate"}
			rows[6] = {keys.pickup_selected_element:upper() .. " / " .. keys.drop_selected_element:upper(), "Pick up / drop"}
		end
		rows[7] = {clone .. " + " .. click, "Clone and place"}
		rows[8] = {keys.clone_selected_element:upper() .. " / " .. keys.destroy_selected_element:upper(), "Clone / delete"}
		rows[9] = {history .. " + " .. keys.undo:upper() .. " / " .. keys.redo:upper(), "Undo / redo"}
		rows[10] = {keys.properties_toggle:upper(), "Edit shared properties"}
		rows[11] = {keys.cancel_group == "-" and "Esc" or "Esc / " .. keys.cancel_group:upper(), "Cancel changes"}
	end
	local drag = click == "Click" and "Drag" or click .. " drag"
	table.insert(rows, 2, {select .. " + " .. drag, "Box select (cursor)"})
	panelWidth = math.ceil(268 * scale)
	for _, row in ipairs(rows) do
		local width = dxGetTextWidth(row[1], scale, "default-bold") + dxGetTextWidth(row[2], scale, "default")
		panelWidth = math.max(panelWidth, math.ceil(width + 40))
	end
	left = right - panelWidth
end, false)
