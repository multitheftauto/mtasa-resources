local browser = GUIState.currentElements
local gui = browser.gui

function showCurrentBrowser(elementArray, ignoredElements, elementType, resourceName, callback, restore)
	if browser.showing then closeCurrentBrowser() end
	if restore and browser.types[browser.row] then
		local previous = browser.types[browser.row]
		elementType, resourceName = previous.name, previous.resource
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
	addEventHandler("onClientGUIWorldClick", root, browser.searchClick)
	addEventHandler("onClientElementCreate", root, browser.prepareSearch)
	addEventHandler("onClientElementDestroyed", root, browser.prepareSearch)
	return guiSetVisible(gui.browser, true)
end

function closeCurrentBrowser()
	if not browser.showing then return end
	browser.showing = false
	local callback = browser.callback
	local element = browser.selectedElement()
	browser.callback = nil
	browser.allowedTypes = nil
	browser.ignored = {}
	removeEventHandler("onClientGUIWorldClick", root, browser.searchClick)
	removeEventHandler("onClientElementCreate", root, browser.prepareSearch)
	removeEventHandler("onClientElementDestroyed", root, browser.prepareSearch)
	browser.stopSearch()
	browser.clearIsolation()
	gui.gridlist:disable()
	guiSetVisible(gui.browser, false)
	Options.saveControl("autosnap")
	if callback then callback(element and getElementID(element) or false) end
end

function isCurrentBrowserShowing()
	return guiGetVisible(gui.browser)
end

addEventHandler("saveloadtest_return", root, function(command)
	if command == "new" and gui.gridlist then browser.prepareSearch() end
end)
