local browser = GUIState.browser
local gui = browser.gui
local preview = browser.preview

local remembered = {}

local function enterPreview()
	browser.dimension = editor_main.getWorkingDimension() + 3
	setElementDimension(localPlayer, browser.dimension)
	setPlayerHudComponentVisible("radar", false)
	setSkyGradient(112, 112, 112, 112, 112, 112)
	setCameraMatrix(preview.x, preview.y, preview.z)
	setCameraInterior(14)
	setFarClipDistance(700)
	setFogDistance(700)
	preview.startRotation()
end

local function leavePreview()
	browser.look.disable()
	preview.stopRotation()
	preview.clearModel()
	setElementDimension(localPlayer, editor_main.getWorkingDimension())
	setCameraInterior(browser.session.interior)
	resetSkyGradient()
	resetFarClipDistance()
	resetFogDistance()
	setPlayerHudComponentVisible("radar", true)
	setCameraMatrix(unpack(browser.session.camera))
end

function startBrowser(elementType, callback, initialCat, initialModel, rememberLast)
	if browser.session or not callback then return false end
	local category, model = initialCat, initialModel
	local previous = remembered[elementType]
	if rememberLast and previous then
		category, model = previous.category, previous.model
	end
	if not browser.loadCatalog(elementType, category) then return false end

	browser.session = {
		callback = callback, category = initialCat, model = initialModel,
		camera = {getCameraMatrix()}, interior = getCameraInterior(),
	}
	enterPreview()
	addEventHandler("onClientGUIWorldClick", root, browser.searchClick)
	bindControl("toggle_cursor", "down", browser.toggleCursor)
	bindControl("browser_confirm", "down", browser.applySelected)
	GUIState.tutorial.advance(elementType)
	guiSetText(gui.search, "Search...")
	gui.list:enable(GUIState.controls.browser_up, GUIState.controls.browser_down)
	browser.showWindow(true)
	browser.prepareSearch(model)
	guiSetInputEnabled(false)
	return true
end

function browser.close()
	if not browser.session then return end
	browser.stopSearch()
	unbindControl("toggle_cursor", "down", browser.toggleCursor)
	unbindControl("browser_confirm", "down", browser.applySelected)
	removeEventHandler("onClientGUIWorldClick", root, browser.searchClick)
	leavePreview()
	browser.showWindow(false)
	browser.setStatus("", "")
	gui.list:disable()
	browser.session = nil
end

function browser.applySelected(button)
	if button and button ~= "left" and button ~= "browser_confirm" then return end
	if not browser.session or GUIState.tutorial.step.disable == "browser" then return end
	local item = gui.list:getSelectedText()
	if not item then return end
	local category, model = gui.dropdown:getRow(), tonumber(item[2])
	remembered[browser.elementType] = {category = category, model = model}
	browser.session.callback(browser.elementType, category, model)
	GUIState.tutorial.advance("confirmed:" .. browser.elementType)
	browser.close()
end

function browser.cancel(button)
	local session = browser.session
	if not session or button ~= "left" or GUIState.tutorial.step.browserOK then return end
	session.callback(browser.elementType, session.category, session.model, true)
	browser.close()
end

function browser.gridlistSelect(row)
	local item = gui.list:getSelectedText()
	if not item then
		if isElement(browser.mainElement) then setElementAlpha(browser.mainElement, 0) end
		browser.setStatus("", "")
		return
	end
	local model = tonumber(item[2])
	preview.setModel(model)
	browser.setStatus(row .. " / " .. gui.list.rowCount, item[1] .. " [" .. model .. "]")
	if not isCursorShowing() then
		if isElement(browser.mainElement) then browser.look.enable() end
		preview.stopRotation()
	end
	GUIState.tutorial.advance("model")
end

function browser.setDoublesided(button)
	if button == "left" and isElement(browser.mainElement) then
		setElementDoubleSided(browser.mainElement, guiCheckBoxGetSelected(gui.doubleside))
	end
end

function browser.toggleCursor()
	if not browser.session or GUIState.tutorial.step.browserDisableCursor then return end
	local item = gui.list:getSelectedText()
	if not item then return end
	local show = not isCursorShowing()
	editor_main.showCursor(show)
	guiSetVisible(gui.window, show)
	if show then
		preview.startRotation(true)
		preview.setModel(tonumber(item[2]))
	else
		if isElement(browser.mainElement) then browser.look.enable(true) end
		preview.stopRotation()
	end
end
