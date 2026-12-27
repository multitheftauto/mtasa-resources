local browser = GUIState.browser
local gui = browser.gui

local function statusLabel()
	local label = guiCreateLabel(0, 0, 1, 0.1, "", true)
	guiSetVisible(label, false)
	guiLabelSetColor(label, 0, 0, 0)
	return label
end

local function positionLabel(label, text, y)
	guiSetText(label, text)
	guiSetPosition(label, GUIState.screenX - guiLabelGetTextExtent(label) + 1, y, false)
end

function browser.setStatus(progress, model)
	positionLabel(gui.searchProgress, progress, 1)
	positionLabel(gui.searchModel, model, 17)
end

function browser.showWindow(visible)
	guiSetVisible(gui.window, visible)
	guiSetVisible(gui.searchProgress, visible)
	guiSetVisible(gui.searchModel, visible)
end

function createElementBrowser()
	local width, height = GUIState.screenX * 0.25, GUIState.screenY
	local columns = {{Element = 0.95 - 60 / width}, {["[ID]"] = 40 / width}}
	gui.window = guiCreateWindow(0, 0, 0.25, 1, "Browse...", true)
	guiSetVisible(gui.window, false)
	guiWindowSetSizable(gui.window, false)
	gui.list = browserList:create(12, 85, width, height - 140, columns, false, gui.window)
	gui.search = guiCreateEdit(12, 50, width, 30, "Search...", false, gui.window)
	gui.ok = guiCreateButton(12, height - 24, width / 2 - 2, 40, "OK", false, gui.window)
	gui.cancel = guiCreateButton(width / 2 + 14, height - 24, width / 2 - 2, 40, "Cancel", false, gui.window)
	gui.doubleside = guiCreateCheckBox(12, height - 50, 110, 20, "Set doublesided", false, false, gui.window)
	gui.searchProgress = statusLabel()
	gui.searchModel = statusLabel()

	gui.list.rightClick = toggleFavourite
	gui.list:addCallback(browser.gridlistSelect)
	gui.list:addDoubleClickCallback(browser.applySelected)
	addEventHandler("onClientGUIChanged", gui.search, browser.searchChanged, false)
	addEventHandler("onClientGUIClick", gui.ok, browser.browserSelected, false)
	addEventHandler("onClientGUIClick", gui.cancel, browser.browserCancelled, false)
	addEventHandler("onClientGUIClick", gui.doubleside, browser.setDoublesided, false)
end
