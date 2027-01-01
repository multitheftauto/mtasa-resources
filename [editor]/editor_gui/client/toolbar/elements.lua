local toolbar = GUIState.toolbar
local definitions = GUIState.definitions.elements
local browser = GUIState.currentElements

local resources = {}
local index = 1

local function updateResources()
	resources = {}
	for name in pairs(definitions) do
		if name ~= "editor_main" then table.insert(resources, name) end
	end
	table.sort(resources)
	if definitions.editor_main then
		table.insert(resources, 1, "editor_main")
	end

	index = 1
	for i, name in ipairs(resources) do
		if name == toolbar.resource then index = i end
	end
	toolbar.resource = resources[index]
end

function toolbar.updateResourceLabel(showHint)
	local name = toolbar.resource
	local text = name == "editor_main" and "DEFAULT" or string.upper(name or "")
	if showHint and #resources > 1 then
		text = text .. " (Scroll to change definition)"
	end
	setSelectedResourceText(text)
end

function scrollEDF(key)
	if not toolbar.visible or not toolbar.isCurrentButtonElement or #resources < 2 then return end
	if key ~= "edf_prev" and key ~= "edf_next" then return end
	local step = key == "edf_prev" and -1 or 1
	index = (index - 1 + step) % #resources + 1
	toolbar.resource = resources[index]
	for icon, item in pairs(toolbar.icons) do
		if item.resource then guiSetVisible(icon, item.resource == toolbar.resource) end
	end
	-- Allow further scrolling, but don't dispatch clicks to the previous EDF.
	toolbar.currentButton = false
	toolbar.updateResourceLabel(true)
end

-- Keep the default toolbar stable. Append new types here in release order.
local defaultOrder = {
	marker = 1, object = 2, ped = 3, pickup = 4, vehicle = 5,
	selectWorldObject = 6, removeWorldObject = 7, blip = 8, radararea = 9, editorColShape = 10, editorColPolygon = 11, water = 12, editorEffect = 13, building = 14, editorSound = 15, editorLight = 16, editorSearchLight = 17,
}

local function sortedElements(resource, elements, seen)
	local items = {}
	for name, definition in pairs(elements) do
		local item = {resource = resource, elementName = name, label = definition.friendlyname or name, shortcut = definition.shortcut}
		local previous = seen[name]
		if previous then
			previous.labelName = previous.label .. " [" .. previous.resource .. "]"
			item.labelName = item.label .. " [" .. resource .. "]"
		end
		seen[name] = item
		table.insert(items, item)
	end
	table.sort(items, function(a, b)
		if resource == "editor_main" then
			local left = defaultOrder[a.elementName] or math.huge
			local right = defaultOrder[b.elementName] or math.huge
			if left ~= right then return left < right end
		end
		if a.label == b.label then return a.elementName < b.elementName end
		return a.label < b.label
	end)
	return items
end

local function addElements(resource, elements, seen)
	local items = sortedElements(resource, elements, seen)
	local size = GUIState.layout.iconSize
	local x = toolbar.offset(GUIState.layout.elementIconsAlign, #items * size)
	local available = getResourceFromName(resource)
	for _, item in ipairs(items) do
		local file = elements[item.elementName].icon
		local path = available and file and ":" .. resource .. "/" .. file
		toolbar.addIcon(x, GUIState.screenY - size, path, item)
		x = x + size
	end
end

function toolbar.refreshElements()
	hideHighlighter()
	for icon, item in pairs(toolbar.icons) do
		if item.resource then
			toolbar.icons[icon] = nil
			destroyElement(icon)
		end
	end
	updateResources()
	local seen = {}
	for resource, elements in pairs(definitions) do
		addElements(resource, elements, seen)
	end
	toolbar.updateResourceLabel(false)
	guiMoveToBack(toolbar.selected)
	GUIState.tutorial.refreshHighlights()
end

local function updateDefinitions(resource, elements)
	definitions[resource] = elements
	if not toolbar.selected then return end
	browser.update()
	toolbar.refreshElements()
	if getElementData(localPlayer, "waitingToStart") then setGUIShowing(false) end
end

addEvent("doLoadEDF", true)
addEventHandler("doLoadEDF", root, function(edf, resource)
	local elements = {}
	for name, definition in pairs(edf.elements) do
		if definition.createable then elements[name] = definition end
	end
	if next(elements) or definitions[resource] then
		updateDefinitions(resource, next(elements) and elements or nil)
	end
end)

addEvent("doUnloadEDF", true)
addEventHandler("doUnloadEDF", root, function(resource)
	updateDefinitions(resource, nil)
end)

addEventHandler("onClientResourceStart", root, function(resource)
	if toolbar.selected and definitions[getResourceName(resource)] then
		toolbar.refreshElements()
	end
end)
