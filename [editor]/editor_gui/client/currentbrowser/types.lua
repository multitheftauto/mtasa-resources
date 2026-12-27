local browser = GUIState.currentElements
local gui = browser.gui

local function allowsType(name, resource)
	if not browser.allowedTypes then return true end
	for _, entry in ipairs(browser.allowedTypes) do
		if entry == name then return true end
		if type(entry) == "table" and entry.elementName == name
			and (not entry.resourceName or entry.resourceName == resource) then
			return true
		end
	end
	return false
end

function browser.update(elementType, resourceName)
	local labels = {"All elements"}
	local counts = {}
	browser.types = {}
	browser.row = 1
	for resource, elements in pairs(GUIState.definitions.elements) do
		for name, definition in pairs(elements) do
			if allowsType(name, resource) then
				local row = #labels + 1
				counts[name] = (counts[name] or 0) + 1
				labels[row] = definition.friendlyname or name
				browser.types[row] = {name = name, resource = resource}
				if name == elementType and resource == resourceName then browser.row = row end
			end
		end
	end

	for row, item in pairs(browser.types) do
		if counts[item.name] > 1 then
			labels[row] = labels[row] .. " [" .. item.resource .. "]"
		end
	end

	if gui.dropdown then gui.dropdown:destroy() end
	local width = guiGetSize(gui.browser, false)
	gui.dropdown = editingControl.dropdown:create{
		x = 12, y = 25, width = width, height = 20, dropWidth = width, dropHeight = 200,
		relative = false, parent = gui.browser, rows = labels,
	}
	gui.dropdown:setValue(browser.row)
	browser.prepareSearch()
end

addEventHandler("onClientDropDownSelect", root, function()
	if not gui.dropdown or source ~= gui.dropdown.GUI.gridlist then return end
	browser.row = gui.dropdown:getRow()
	browser.prepareSearch()
end)
