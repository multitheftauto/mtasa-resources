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

local function createBuildingGuide()
	local width, height = 420, 372
	local window = guiCreateWindow((GUIState.screenX - width) / 2, (GUIState.screenY - height) / 2,
		width, height, "Buildings explained", false)
	guiWindowSetSizable(window, false)
	guiSetVisible(window, false)

	local function section(y, title, text)
		local heading = guiCreateLabel(18, y, width - 36, 20, title, false, window)
		guiSetFont(heading, "default-bold-small")
		guiLabelSetColor(heading, 255, 210, 90)
		local body = guiCreateLabel(18, y + 21, width - 36, 50, text, false, window)
		guiLabelSetHorizontalAlign(body, "left", true)
	end

	section(32, "Use a building for fixed scenery",
		"Choose a building for a road, wall or house that stays in place during play. You can still move and rotate it in the editor.")
	section(106, "Use an object for movement or customisation",
		"Choose an object for a moving gate or lift, or if you need to resize a model, replace textures or make it double-sided.")
	section(180, "Glass, shadows and sound",
		"Buildings can show a model's glass and shadows. Objects lack these features. Punching a building may produce no impact sound.")
	section(254, "Both use the same model browser",
		"Both support interiors, dimensions and collisions. Choose Building or Object on the toolbar before placing a model. Changing the model keeps its type.")

	local close = guiCreateButton((width - 110) / 2, height - 42, 110, 30, "Close", false, window)
	addEventHandler("onClientGUIClick", close, function(button)
		if button == "left" then guiSetVisible(window, false) end
	end, false)
	return window
end

function browser.showWindow(visible)
	if not visible then guiSetVisible(gui.buildingGuide, false) end
	guiSetVisible(gui.window, visible)
	guiSetVisible(gui.searchProgress, visible)
	guiSetVisible(gui.searchModel, visible)
end

function createElementBrowser()
	local width, height = GUIState.screenX * 0.25 - 24, GUIState.screenY
	local columns = {{Element = 0.95 - 60 / width}, {["[ID]"] = 40 / width}}
	gui.window = guiCreateWindow(0, 0, 0.25, 1, "Browse...", true)
	guiSetVisible(gui.window, false)
	guiWindowSetSizable(gui.window, false)
	local stacked = width < 268
	gui.list = browserList:create(12, 85, width, height - (stacked and 180 or 154), columns, false, gui.window)
	gui.search = guiCreateEdit(12, 50, width, 30, "Search...", false, gui.window)
	gui.ok = guiCreateButton(12, height - 38, width / 2 - 2, 30, "OK", false, gui.window)
	gui.cancel = guiCreateButton(width / 2 + 14, height - 38, width / 2 - 2, 30, "Cancel", false, gui.window)
	gui.doubleside = guiCreateCheckBox(12, height - (stacked and 89 or 63), 110, 20, "Set doublesided", false, false, gui.window)
	local buttonWidth = stacked and width or width / 2 - 2
	gui.explainBuildings = guiCreateButton(12 + width - buttonWidth, height - 65, buttonWidth, 23, "Buildings explained", false, gui.window)
	gui.buildingGuide = createBuildingGuide()
	addEventHandler("onClientGUIClick", gui.explainBuildings, function(button)
		if button ~= "left" then return end
		guiSetVisible(gui.buildingGuide, true)
		guiBringToFront(gui.buildingGuide)
	end, false)
	gui.searchProgress = statusLabel()
	gui.searchModel = statusLabel()

	gui.list.rightClick = browser.toggleFavourite
	gui.list.callback = browser.gridlistSelect
	gui.list.doubleClickCallback = browser.applySelected
	addEventHandler("onClientGUIChanged", gui.search, browser.searchChanged, false)
	addEventHandler("onClientGUIClick", gui.ok, browser.applySelected, false)
	addEventHandler("onClientGUIClick", gui.cancel, browser.cancel, false)
	addEventHandler("onClientGUIClick", gui.doubleside, browser.setDoublesided, false)
end
