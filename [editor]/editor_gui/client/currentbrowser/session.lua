local browser = GUIState.currentElements
local gui = browser.gui

local isolated
local workingDimension, playerDimension

local function moveTree(element, dimension)
	setElementDimension(element, dimension)
	for _, child in ipairs(getElementChildren(element)) do
		moveTree(child, dimension)
	end
end

local function isolate(element)
	if isolated == element then return end
	-- A server-side deletion may already have moved the element into undo history.
	if isElement(isolated) and getElementDimension(isolated) == workingDimension + 2 then
		moveTree(isolated, workingDimension)
	end
	if not isolated then
		workingDimension = editor_main.getWorkingDimension()
		playerDimension = getElementDimension(localPlayer)
		setElementDimension(localPlayer, workingDimension + 2)
	elseif not element and getElementDimension(localPlayer) == workingDimension + 2 then
		setElementDimension(localPlayer, playerDimension)
	end
	if element then moveTree(element, workingDimension + 2) end
	isolated = element
end

function browser.clearIsolation()
	if not isolated then return end
	isolate(nil)
	guiCheckBoxSetSelected(gui.isolate, false)
end

addEventHandler("onClientResourceStop", resourceRoot, function()
	if isolated then isolate(nil) end
end)

local function selectedElement()
	local row = gui.gridlist:getSelectedText()
	local element = row and row.element
	if not isElement(element) then return false end
	local dimension = element == isolated and workingDimension + 2 or editor_main.getWorkingDimension()
	if getElementDimension(element) ~= dimension or not browser.matchesQuery(element) then return false end
	return element
end

function browser.isolateClick()
	local element = guiCheckBoxGetSelected(gui.isolate) and selectedElement()
	isolate(element or nil)
	if not element then guiCheckBoxSetSelected(gui.isolate, false) end
end

local function canRestore(element)
	return element and not browser.callback and getElementType(element) == "removeWorldObject"
		and editor_main.getSelectedElement() == element
end

function browser.gridlistClick()
	local element = selectedElement()
	if element and not browser.callback then
		if editor_main.getSelectedElement() ~= element or editor_main.getSubmode() ~= 2 then
			editor_main.selectElement(element, 2, false, true, false, true)
		end
	end
	guiSetEnabled(gui.restore, canRestore(element))
	if not element then
		cancelAutoSnap()
		browser.clearIsolation()
		return
	end
	if GUIState.options.autosnap:getValue() then autoSnap(element) else cancelAutoSnap() end
	if isolated then isolate(element) end
end

function browser.doubleClick()
	local element = selectedElement()
	if element and not browser.callback then editor_main.selectElement(element, 2) end
end

function restoreSelectedElement()
	if browser.showing and canRestore(selectedElement()) then
		-- The server's destruction event refreshes this list without losing the filter.
		editor_main.destroySelectedElement()
	end
end

local function listen(handler)
	handler("onClientGUIWorldClick", root, browser.searchClick)
	handler("onClientElementCreate", root, browser.prepareSearch)
	handler("onClientElementDestroyed", root, browser.prepareSearch)
end

function showCurrentBrowser(elementArray, ignoredElements, elementType, resourceName, callback, restore)
	if browser.showing then closeCurrentBrowser() end
	if restore and gui.dropdown then
		local previous = browser.types[gui.dropdown:getRow()]
		if previous then elementType, resourceName = previous.name, previous.resource end
	end

	browser.showing = true
	browser.allowedTypes = elementArray
	browser.ignored = {}
	for _, element in ipairs(ignoredElements or {}) do
		browser.ignored[element] = true
	end
	browser.callback = callback
	guiSetText(gui.close, callback and "OK" or "Close")
	browser.update(elementType, resourceName)
	gui.gridlist:enable(GUIState.controls.currentelements_up, GUIState.controls.currentelements_down)
	listen(addEventHandler)
	return guiSetVisible(gui.browser, true)
end

function closeCurrentBrowser()
	if not browser.showing then return end
	browser.showing = false
	cancelAutoSnap()
	local callback = browser.callback
	local element = selectedElement()
	browser.callback = nil
	browser.allowedTypes = nil
	browser.ignored = {}
	listen(removeEventHandler)
	browser.stopSearch()
	browser.clearIsolation()
	gui.gridlist:disable()
	guiSetVisible(gui.browser, false)
	Options.saveControl("autosnap")
	if callback then callback(element) end
end

function isCurrentBrowserShowing()
	return guiGetVisible(gui.browser)
end

addEventHandler("syncMapSettings", root, function(_, mapChanged)
	if mapChanged then browser.prepareSearch() end
end)
