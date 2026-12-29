local focused
local heldKey, repeatTimer

local function stopRepeat()
	if repeatTimer and isTimer(repeatTimer) then killTimer(repeatTimer) end
	heldKey, repeatTimer = nil, nil
end

addEventHandler("onClientMTAFocusChange", root, stopRepeat)

local function moveSelection(delay)
	repeatTimer = nil
	local list = focused
	if not list or not heldKey or list.rowCount == 0 then return end
	local row = list.selected
	if heldKey == list.keyUp then
		row = row <= 1 and list.rowCount or row - 1
	else
		row = row >= list.rowCount and 1 or row + 1
	end
	list:setSelected(row)
	if focused ~= list or not heldKey then return end
	list:centre(row)
	repeatTimer = setTimer(moveSelection, delay, 1, math.max(50, delay - 100))
end

local function handleKey(key, state)
	if state == "up" then
		if key == heldKey then stopRepeat() end
		return
	end
	stopRepeat()
	heldKey = key
	moveSelection(500)
end

local function focusKeyboard(list)
	if focused == list then return end
	stopRepeat()
	if focused then
		unbindKey(focused.keyUp, "both", handleKey)
		unbindKey(focused.keyDown, "both", handleKey)
	end
	focused = list
	if focused then
		bindKey(focused.keyUp, "both", handleKey)
		bindKey(focused.keyDown, "both", handleKey)
	end
end

-- The last opened or clicked list owns keyboard navigation.
local active = {}

local function removeList(list)
	for index, current in ipairs(active) do
		if current == list then
			table.remove(active, index)
			return
		end
	end
end

local function focus(list)
	removeList(list)
	table.insert(active, list)
	focusKeyboard(list)
end

local function updateScrollbars()
	for _, list in ipairs(active) do list:checkScrollbar() end
end

local function click(button, state)
	if state == "up" then return end
	for _, list in ipairs(active) do
		if source == list.gridlist then
			focus(list)
			stopRepeat()
			local row = list.clickedRow and list:clickedRow(button) or guiGridListGetSelectedItem(source)
			list:setSelected(row >= 0 and list.startKey + row or 0, button)
			-- Only the editor event carries a state. The native event sends coordinates.
			if button == "right" and state == "down" and list.rightClick then list.rightClick(list.gridlist) end
			return
		end
	end
end

local function doubleClick()
	for _, list in ipairs(active) do
		if source == list.gridlist and list.doubleClickCallback then
			list.doubleClickCallback()
			return
		end
	end
end

local function wheel(key)
	local hovered = guiGetMouseOverElement()
	for _, list in ipairs(active) do
		if hovered == list.gridlist then
			list:showRows(list.startKey + (key == "mouse_wheel_up" and -3 or 3))
			return
		end
	end
end

function browserList:enable(up, down)
	if self.enabled then return true end
	if #active == 0 then
		addEventHandler("onClientRender", root, updateScrollbars)
		addEventHandler("onClientGUIMouseDown", root, click)
		addEventHandler("onClientGUIDoubleClick", root, doubleClick)
		bindKey("mouse_wheel_up", "down", wheel)
		bindKey("mouse_wheel_down", "down", wheel)
	end
	self.enabled = true
	self.keyUp, self.keyDown = up or "arrow_u", down or "arrow_d"
	focus(self)
	return true
end

function browserList:disable()
	if not self.enabled then return true end
	self.enabled = false
	removeList(self)
	focusKeyboard(active[#active])
	if #active == 0 then
		removeEventHandler("onClientRender", root, updateScrollbars)
		removeEventHandler("onClientGUIMouseDown", root, click)
		removeEventHandler("onClientGUIDoubleClick", root, doubleClick)
		unbindKey("mouse_wheel_up", "down", wheel)
		unbindKey("mouse_wheel_down", "down", wheel)
	end
	return true
end
