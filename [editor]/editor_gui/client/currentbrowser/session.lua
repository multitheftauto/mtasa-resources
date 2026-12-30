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
		and editor_main.getSelectedElement() == element and #editor_main.getSelectedElements() == 1
end

local function updateCheckbox()
	local any, all = false, true
	for _, row in ipairs(gui.gridlist.rowList) do
		if browser.selected[row.element] then
			any = true
		elseif editor_main.isGroupSelectable(row.element) then
			any, all = true, false
			break
		end
	end
	guiSetEnabled(gui.selectAll, any)
	guiCheckBoxSetSelected(gui.selectAll, any and all)
end

-- Row focus drives the camera and isolation. Membership comes from the editor.
function browser.selectionChanged()
	if not browser.showing or browser.callback then return end
	local selected = editor_main.getSelectedElements()
	browser.selected = {}
	for _, element in ipairs(selected) do browser.selected[element] = true end
	local list = gui.gridlist
	for index = list.startKey, math.min(list.rowCount, list.startKey + list.visibleRows - 1) do
		list.styleRow(list.gridlist, index - list.startKey, list.rowList[index])
	end
	list:highlightSelection()
	guiSetEnabled(gui.restore, canRestore(selectedElement()))
	updateCheckbox()
end

function browser.resultsChanged()
	if browser.callback then return end
	browser.selectionChanged()
	local primary = editor_main.getSelectedElement()
	local first
	for index, row in ipairs(gui.gridlist.rowList) do
		if row.element == primary then first = index break end
		if not first and browser.selected[row.element] then first = index end
	end
	if first then
		gui.gridlist.selected = first
		gui.gridlist:centre(first)
		gui.gridlist:highlightSelection()
		guiSetEnabled(gui.restore, canRestore(selectedElement()))
	end
end

function browser.selectAllClick()
	if not browser.showing or browser.callback then return end
	local state = guiCheckBoxGetSelected(gui.selectAll)
	browser.flushSearch()
	browser.clearIsolation()
	cancelAutoSnap()
	local elements = {}
	for _, row in ipairs(gui.gridlist.rowList) do
		if state or browser.selected[row.element] then elements[#elements + 1] = row.element end
	end
	if #elements > 0 then editor_main.setElementsSelected(elements, state) end
	updateCheckbox()
end

function browser.multiSelectDown()
	return exports.editor_main:isMultiSelectDown()
end

function browser.gridlistClick(_, button)
	local element = selectedElement()
	if element and not browser.callback then
		local additive = button == "left" and browser.multiSelectDown()
		if additive then browser.clearIsolation() end
		if button == "left" and not isolated and browser.selected[element] then
			editor_main.setElementsSelected({element}, false)
			cancelAutoSnap()
			return
		elseif button == "left" and not isolated and editor_main.isGroupSelectable(element) then
			editor_main.setElementsSelected({element}, true)
		elseif button == "left" and editor_main.isElementLocked(element) then
			outputMessage("Unlock this element before selecting it.", 255, 180, 0)
			return
		elseif additive then
			outputMessage("This element cannot be added to the selection.", 255, 180, 0)
			return
		elseif editor_main.getSelectedElement() ~= element or editor_main.getSubmode() ~= 2 then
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
	if browser.multiSelectDown() then return end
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
	handler("onEditorSelectionChanged", localPlayer, browser.selectionChanged)
	handler("onClientGUIWorldClick", root, browser.searchClick)
	handler("onClientElementCreate", root, browser.queueRefresh)
	handler("onClientElementDestroyed", root, browser.queueRefresh)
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
	guiGridListSetSelectionMode(gui.gridlist.gridlist, callback and 0 or 1)
	browser.selected = {}
	guiSetVisible(gui.selectAll, not callback)
	gui.resize()
	guiSetText(gui.close, callback and "OK" or "Close")
	browser.update(elementType, resourceName)
	gui.gridlist:enable(GUIState.controls.currentelements_up, GUIState.controls.currentelements_down)
	listen(addEventHandler)
	return guiSetVisible(gui.browser, true)
end

function closeCurrentBrowser()
	if not browser.showing then return end
	browser.showing = false
	browser.returnToFreecam = nil
	cancelAutoSnap()
	local callback = browser.callback
	local element = selectedElement()
	browser.callback = nil
	browser.selected = nil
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
