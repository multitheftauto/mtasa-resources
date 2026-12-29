local browser = GUIState.currentElements
local gui = browser.gui

local function resized()
	local windowWidth, windowHeight = guiGetSize(gui.browser, false)
	local contentWidth = windowWidth - 24
	gui.gridlist:setSize(contentWidth, windowHeight - (browser.callback and 138 or 163))
	guiSetPosition(gui.selectAll, 12, windowHeight - 76, false)
	guiSetSize(gui.selectAll, contentWidth, 23, false)
	guiSetSize(gui.search, contentWidth, 30, false)
	if gui.dropdown then gui.dropdown:setSize(contentWidth, 20, contentWidth, 200, false) end
	GUIState.options.autosnap:setPosition(12, windowHeight - 48, false)
	guiSetPosition(gui.isolate, 12, windowHeight - 24, false)
	guiSetPosition(gui.close, windowWidth / 4 * 3, windowHeight - 40, false)
	guiSetSize(gui.close, windowWidth / 4, 40, false)
	guiSetPosition(gui.restore, windowWidth / 4 * 2 - 10, windowHeight - 40, false)
	guiSetSize(gui.restore, windowWidth / 4, 40, false)
end

function createCurrentBrowser()
	local windowWidth, windowHeight = GUIState.screenX * 0.25, GUIState.screenY
	gui.browser = guiCreateWindow(0.75, 0, 0.25, 1, "Current Elements...", true)
	gui.gridlist = browserList:create(12, 85, windowWidth - 24, windowHeight - 163, {{["Name [ID]"] = 0.85}}, false, gui.browser)
	gui.selectAll = guiCreateCheckBox(12, windowHeight - 76, windowWidth - 24, 23, "Select all", false, false, gui.browser)
	gui.search = guiCreateEdit(12, 50, windowWidth - 24, 30, "Search...", false, gui.browser)
	GUIState.options.autosnap = editingControl.boolean:create{
		x = 12, y = windowHeight - 48, width = windowWidth / 2, height = 30,
		relative = false, parent = gui.browser, label = "Autosnap camera",
	}
	gui.isolate = guiCreateCheckBox(12, windowHeight - 24, windowWidth / 2, 30, "Isolate element", false, false, gui.browser)
	gui.restore = guiCreateButton(windowWidth / 4 * 2 - 10, windowHeight - 40, windowWidth / 4, 40, "Restore", false, gui.browser)
	gui.close = guiCreateButton(windowWidth / 4 * 3, windowHeight - 40, windowWidth / 4, 40, "Close", false, gui.browser)
	guiSetProperty(gui.browser, "RelativeMinSize", "w:0.250000 h:0.400000")
	guiSetVisible(gui.browser, false)
	-- Only visible rows exist in the native grid. Restore their membership after scrolling.
	function gui.gridlist:highlightSelection()
		if browser.callback then return browserList.highlightSelection(self) end
		guiGridListSetSelectedItem(self.gridlist, -1, 1)
		if not browser.selected then return end
		for index = self.startKey, math.min(self.rowCount, self.startKey + self.visibleRows - 1) do
			if browser.selected[self.rowList[index].element] then
				guiGridListSetSelectedItem(self.gridlist, index - self.startKey, 1, false)
			end
		end
	end

	function gui.gridlist:clickedRow(button)
		if browser.callback or button ~= "left" or not browser.multiSelectDown() then
			return guiGridListGetSelectedItem(self.gridlist)
		end
		-- With the modifier held the first selected row may be an earlier click.
		local marked = {}
		for _, item in ipairs(guiGridListGetSelectedItems(self.gridlist)) do
			local row = self.rowList[self.startKey + item.row]
			if row and not browser.selected[row.element] then return item.row end
			marked[item.row] = true
		end
		for index = self.startKey, math.min(self.rowCount, self.startKey + self.visibleRows - 1) do
			local row = index - self.startKey
			if browser.selected[self.rowList[index].element] and not marked[row] then return row end
		end
		return -1
	end
	gui.gridlist.styleRow = function(grid, row, item)
		local selected = browser.selected and browser.selected[item.element]
		guiGridListSetItemText(grid, row, 1, selected and "[x] " .. item[1] or item[1], false, false)
		if selected then
			guiGridListSetItemColor(grid, row, 1, 105, 255, 155)
		elseif exports.editor_main:isElementLocked(item.element) then
			guiGridListSetItemColor(grid, row, 1, 255, 255, 0)
		else
			guiGridListSetItemColor(grid, row, 1, 255, 255, 255)
		end
	end
	gui.resize = resized
	addEventHandler("onClientGUIClick", gui.selectAll, browser.selectAllClick, false)
	addEventHandler("onClientGUIChanged", gui.search, browser.searchChanged, false)
	addEventHandler("onClientGUIClick", gui.close, closeCurrentBrowser, false)
	addEventHandler("onClientGUIClick", gui.isolate, browser.isolateClick, false)
	addEventHandler("onClientGUIClick", gui.restore, restoreSelectedElement, false)
	addEventHandler("onClientGUISize", gui.browser, resized, false)
	gui.gridlist.callback = browser.gridlistClick
	gui.gridlist.doubleClickCallback = browser.doubleClick
end
