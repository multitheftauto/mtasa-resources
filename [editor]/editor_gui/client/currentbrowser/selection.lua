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

function browser.clearIsolation()
	if not isolated then return end
	if isElement(isolated) then moveTree(isolated, workingDimension) end
	moveTree(localPlayer, workingDimension)
	guiCheckBoxSetSelected(gui.isolate, false)
	isolated = nil
end

function browser.selectedElement()
	local element = browser.results[gui.gridlist:getSelected()]
	return isElement(element) and element or false
end

function browser.isolateClick()
	local element = browser.selectedElement()
	if not element or not guiCheckBoxGetSelected(gui.isolate) then
		browser.clearIsolation()
		guiCheckBoxSetSelected(gui.isolate, false)
		return
	end
	workingDimension = editor_main.getWorkingDimension()
	isolated = element
	moveTree(localPlayer, workingDimension + 2)
	moveTree(element, workingDimension + 2)
end

function browser.gridlistClick(row)
	local element = browser.results[row]
	if not isElement(element) then
		browser.clearIsolation()
		return
	end
	editor_main.selectElement(element, 2, false, element, element, true)
	if GUIState.options.autosnap:getValue() then autoSnap(element) end
	if isolated then
		if isElement(isolated) then moveTree(isolated, workingDimension) end
		moveTree(element, workingDimension + 2)
		isolated = element
	end
end

function browser.doubleClick()
	local element = browser.selectedElement()
	if element and not browser.callback then editor_main.selectElement(element, 2) end
end

function restoreSelectedElement()
	if browser.selectedElement() then
		editor_main.destroySelectedElement()
		closeCurrentBrowser()
		setTimer(function() showCurrentBrowser() end, 100, 1)
	end
end
