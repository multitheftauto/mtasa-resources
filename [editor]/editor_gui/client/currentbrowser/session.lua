local browser = GUIState.currentElements
local gui = browser.gui

local isolated
local workingDimension

local function moveTree(element, dimension)
	setElementDimension(element, dimension)
	for _, child in ipairs(getElementChildren(element)) do
		moveTree(child, dimension)
	end
end

local function isolate(element)
	if isolated == element then return end
	if isElement(isolated) then moveTree(isolated, workingDimension) end
	if not isolated then workingDimension = editor_main.getWorkingDimension() end
	local dimension = element and workingDimension + 2 or workingDimension
	if not isolated or not element then moveTree(localPlayer, dimension) end
	if element then moveTree(element, dimension) end
	isolated = element
end

function browser.clearIsolation()
	if not isolated then return end
	isolate(nil)
	guiCheckBoxSetSelected(gui.isolate, false)
end

local function selectedElement()
	local row = gui.gridlist:getSelectedText()
	local element = row and row.element
	return isElement(element) and element or false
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
		editor_main.selectElement(element, 2, false, element, element, true)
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
		editor_main.destroySelectedElement()
		closeCurrentBrowser()
		setTimer(showCurrentBrowser, 100, 1)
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

addEventHandler("saveloadtest_return", root, function(command)
	if command == "new" then browser.prepareSearch() end
end)
