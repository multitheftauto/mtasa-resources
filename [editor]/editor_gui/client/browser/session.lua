local browser = GUIState.browser
local gui = browser.gui

local remembered = {}
local session

local function enterPreview()
	local preview = browser.preview
	browser.dimension = editor_main.getWorkingDimension() + 3
	setElementDimension(localPlayer, browser.dimension)
	setPlayerHudComponentVisible("radar", false)
	setSkyGradient(112, 112, 112, 112, 112, 112)
	setCameraMatrix(preview.x, preview.y, preview.z)
	setCameraInterior(14)
	setFarClipDistance(700)
	setFogDistance(700)
	browser.look.up = "browser_zoom_in"
	browser.look.down = "browser_zoom_out"
	setFreelookEvents(true)
	addEventHandler("onClientRender", root, rotateMesh)
end

local function leavePreview()
	if isElementLookEnabled() then disableElementLook(true) end
	setFreelookEvents(false)
	removeEventHandler("onClientRender", root, rotateMesh)
	if isElement(browser.mainElement) then
		setElementAlpha(browser.mainElement, 255)
		destroyElement(browser.mainElement)
	end
	browser.mainElement = nil
	setElementDimension(localPlayer, editor_main.getWorkingDimension())
	setCameraInterior(session.interior)
	resetSkyGradient()
	resetFarClipDistance()
	resetFogDistance()
	setPlayerHudComponentVisible("radar", true)
	setCameraMatrix(unpack(session.camera))
end

function startBrowser(elementType, callback, initialCat, initialModel, rememberLast)
	if browser.enabled or not callback then return false end
	local category, model = initialCat, initialModel
	local previous = remembered[elementType]
	if rememberLast and previous then
		category, model = previous.category, previous.model
	end
	if not browser.loadCatalog(elementType, category) then return false end

	local x, y, z, lx, ly, lz = getCameraMatrix()
	session = {
		callback = callback, category = initialCat, model = initialModel,
		camera = {x, y, z, lx, ly, lz}, interior = getCameraInterior(),
	}
	browser.enabled = true
	enterPreview()
	addEventHandler("onClientGUIWorldClick", root, browser.searchClick)
	bindControl("toggle_cursor", "down", browser.toggleCursor)
	bindControl("browser_confirm", "down", browser.browserSelected)
	if GUIState.tutorial.flags.browserBind == elementType then tutorialNext() end
	guiSetText(gui.search, "Search...")
	gui.list:enable(GUIState.controls.browser_up, GUIState.controls.browser_down)
	browser.showWindow(true)
	browser.prepareSearch(model)
	guiSetInputEnabled(false)
	return true
end

function browser.close()
	if not browser.enabled then return end
	browser.enabled = false
	browser.cancelSearch()
	unbindControl("toggle_cursor", "down", browser.toggleCursor)
	unbindControl("browser_confirm", "down", browser.browserSelected)
	removeEventHandler("onClientGUIWorldClick", root, browser.searchClick)
	leavePreview()
	browser.showWindow(false)
	browser.setStatus("", "")
	gui.list:disable()
	session = nil
end

function browser.browserSelected(button)
	if button == "left" or button == "browser_confirm" then browser.applySelected() end
end

function browser.applySelected()
	if not session or GUIState.tutorial.flags.browserDisableKeys then return end
	local item = gui.list:getSelectedText()
	if not item or not tonumber(item[2]) then return end
	local category, model = gui.dropdown:getRow(), tonumber(item[2])
	remembered[browser.elementType] = {category = category, model = model}
	session.callback(browser.elementType, category, model)
	if GUIState.tutorial.flags.browserOK == browser.elementType then tutorialNext() end
	browser.close()
end

function browser.browserCancelled(button)
	if not session or button ~= "left" or GUIState.tutorial.flags.browserOK then return end
	session.callback(browser.elementType, session.category, session.model, true)
	browser.close()
end
