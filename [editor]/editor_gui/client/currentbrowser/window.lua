local browser = GUIState.currentElements
local gui = browser.gui

local isResizing = false
local function resizeStop(button, state)
	if state == "up" then
		browser.prepareSearch()
		removeEventHandler("onClientClick", root, resizeStop)
		isResizing = false
	end
end

local function resized()
	local windowWidth, windowHeight = guiGetSize(gui.browser, false)
	gui.gridlist:setSize(windowWidth, windowHeight - 128)
	guiSetSize(gui.search, windowWidth, 30, false)
	gui.dropdown:setSize(windowWidth, 20, windowWidth, 200, false)
	GUIState.options.autosnap:setPosition(12, windowHeight - 48, false)
	guiSetPosition(gui.isolate, 12, windowHeight - 24, false)
	guiSetPosition(gui.close, windowWidth / 4 * 3, windowHeight - 40, false)
	guiSetSize(gui.close, windowWidth / 4, 40, false)
	guiSetPosition(gui.restore, windowWidth / 4 * 2 - 10, windowHeight - 40, false)
	guiSetSize(gui.restore, windowWidth / 4, 40, false)
	if not isResizing then
		addEventHandler("onClientClick", root, resizeStop)
	end
	isResizing = true
end

function createCurrentBrowser()
	local width, height = 0.25, 1
	local windowWidth = GUIState.screenX * width
	local windowHeight = GUIState.screenY * height
	gui.browser = guiCreateWindow(1 - width, 0, width, height, "Current Elements...", true)
	gui.gridlist = browserList:create(12, 85, windowWidth, windowHeight - 128, {{["Name [ID]"] = 0.85}}, false, gui.browser)
	gui.search = guiCreateEdit(12, 50, windowWidth, 30, "Search...", false, gui.browser)
	GUIState.options.autosnap = editingControl.boolean:create{
		x = 12, y = windowHeight - 48, width = windowWidth / 2, height = 30,
		relative = false, parent = gui.browser, label = "Autosnap camera",
	}
	gui.isolate = guiCreateCheckBox(12, windowHeight - 24, windowWidth / 2, 30, "Isolate element", false, false, gui.browser)
	gui.restore = guiCreateButton(windowWidth / 4 * 2 - 10, windowHeight - 40, windowWidth / 4, 40, "Restore", false, gui.browser)
	gui.close = guiCreateButton(windowWidth / 4 * 3, windowHeight - 40, windowWidth / 4, 40, "Close", false, gui.browser)
	guiSetProperty(gui.browser, "RelativeMinSize", "w:0.250000 h:0.400000")
	guiSetAlpha(gui.browser, 50)
	if isElement(gui.gridlist) then
		guiSetAlpha(gui.gridlist, 50)
	end
	guiSetAlpha(gui.search, 50)
	guiSetVisible(gui.browser, false)
	gui.gridlist.styleRow = function(grid, row, index)
		if exports.editor_main:isElementLocked(browser.results[index]) then
			guiGridListSetItemColor(grid, row, 1, 255, 255, 0)
		end
	end
	browser.update()
	addEventHandler("onClientGUIChanged", gui.search, browser.searchChanged, false)
	addEventHandler("onClientGUIClick", gui.close, closeCurrentBrowser, false)
	addEventHandler("onClientGUIClick", gui.isolate, browser.isolateClick, false)
	addEventHandler("onClientGUIClick", gui.restore, restoreSelectedElement, false)
	addEventHandler("onClientGUISize", gui.browser, resized, false)
	gui.gridlist:addCallback(browser.gridlistClick)
	gui.gridlist:addDoubleClickCallback(browser.doubleClick)
end
