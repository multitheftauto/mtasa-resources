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
	browserList.focusKeyboard(list)
end

local function updateScrollbars()
	for _, list in ipairs(active) do list:checkScrollbar() end
end

local function click(button, state)
	if state == "up" then return end
	for _, list in ipairs(active) do
		if source == list.gridlist then
			focus(list)
			local row = guiGridListGetSelectedItem(source)
			list:setSelected(row >= 0 and list.startKey + row or 0)
			if button == "right" and list.rightClick then list.rightClick(list.gridlist) end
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
	browserList.focusKeyboard(active[#active])
	if #active == 0 then
		removeEventHandler("onClientRender", root, updateScrollbars)
		removeEventHandler("onClientGUIMouseDown", root, click)
		removeEventHandler("onClientGUIDoubleClick", root, doubleClick)
		unbindKey("mouse_wheel_up", "down", wheel)
		unbindKey("mouse_wheel_down", "down", wheel)
	end
	return true
end
