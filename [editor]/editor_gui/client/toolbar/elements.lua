local toolbar = GUIState.toolbar
local definitions = GUIState.definitions.elements
local browser = GUIState.currentElements

local function sortedElements(resource, elements, seen)
	local items = {}
	for name, definition in pairs(elements) do
		local item = {resource = resource, elementName = name, name = definition.friendlyname or name}
		local previous = seen[name]
		if previous then
			previous.labelName = previous.name .. " [" .. previous.resource .. "]"
			item.labelName = item.name .. " [" .. resource .. "]"
		end
		seen[name] = item
		table.insert(items, item)
	end
	table.sort(items, function(a, b)
		if a.name == b.name then return a.elementName < b.elementName end
		return a.name < b.name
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
		local icon = toolbar.addIcon(x, GUIState.screenY - size, path, {
			type = "elementIcons", clicked = elementIcons_Clicked, mouseOver = elementIconsMouseOver,
		})
		toolbar.elementIcons[icon] = item
		guiSetVisible(icon, toolbar.visible and resource == toolbar.resource)
		x = x + size
	end
end

function toolbar.refreshElements()
	hideHighlighter()
	for icon in pairs(toolbar.elementIcons) do
		toolbar.elementIcons[icon] = nil
		toolbar.icons[icon] = nil
		destroyElement(icon)
	end
	toolbar.updateResources()
	local seen = {}
	for resource, elements in pairs(definitions) do
		addElements(resource, elements, seen)
	end
	toolbar.updateResourceLabel(false)
	guiMoveToBack(toolbar.selected)
end

local function updateDefinitions(resource, elements)
	definitions[resource] = elements
	if not toolbar.selected then return end
	browser.update()
	browser.gui.dropdown:setValue(1)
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
