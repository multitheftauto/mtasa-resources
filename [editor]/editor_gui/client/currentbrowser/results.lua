local browser = GUIState.currentElements
local gui = browser.gui

local function matchesResource(actual, expected)
	return actual == expected or (actual == "edf" and expected == "editor_main")
end

local function matches(element, kind, resource, dimension)
	-- Player tracking blips live outside the map and have no editor ID.
	if kind == "blip" and getElementType(getElementParent(element)) ~= "mapContainer" then return false end
	if browser.ignored[element] or isElementLocal(element) then return false end
	if getElementDimension(element) ~= dimension or editor_main.isEditorElement(element) then return false end
	if edf.edfGetParent(element) ~= element then return false end
	local creator = edf.edfGetCreatorResource(element)
	local name = creator and getResourceName(creator)
	return matchesResource(name, resource)
end

local function formatRow(element, kind)
	local id = tostring(getElementID(element))
	if kind == "object" or kind == "building" or kind == "vehicle" or kind == "ped" then
		local model = getElementModel(element) or getElementData(element, "model") or "Unknown"
		return id .. " [" .. model .. "]"
	end
	return id
end

local function searchQuery()
	local text = guiGetText(gui.search)
	return text == "Search..." and "" or text:lower()
end

-- A click can arrive before the delayed search has rebuilt the rows.
function browser.matchesQuery(element)
	local query = searchQuery()
	return query == "" or formatRow(element, getElementType(element)):lower():find(query, 1, true)
end

function browser.prepareSearch()
	if not browser.showing then return end
	browser.cancelSearch()
	browser.clearIsolation()
	local dimension = editor_main.getWorkingDimension()
	local query = searchQuery()
	local rows = {}
	local selected = gui.dropdown:getRow()
	for row, item in pairs(browser.types) do
		if selected == 1 or selected == row then
			for _, element in ipairs(getElementsByType(item.name)) do
				if matches(element, item.name, item.resource, dimension) then
					local text = formatRow(element, item.name)
					if query == "" or string.find(string.lower(text), query, 1, true) then
						rows[#rows + 1] = {text, element = element}
					end
				end
			end
		end
	end
	gui.gridlist:setRows(rows)
	browser.resultsChanged()
end

function browser.allowsType(types, name, resource)
	if not types then return true end
	for _, entry in ipairs(types) do
		if entry == name then return true end
		if type(entry) == "table" and entry.elementName == name
			and (not entry.resourceName or matchesResource(resource, entry.resourceName)) then
			return true
		end
	end
	return false
end

function browser.update(elementType, resourceName)
	if not browser.showing then return end
	local labels = {"All elements"}
	local counts = {}
	browser.types = {}
	local selected = 1
	for resource, elements in pairs(GUIState.definitions.elements) do
		for name, definition in pairs(elements) do
			if browser.allowsType(browser.allowedTypes, name, resource) then
				local row = #labels + 1
				counts[name] = (counts[name] or 0) + 1
				labels[row] = definition.friendlyname or name
				browser.types[row] = {name = name, resource = resource}
				if name == elementType and resource == resourceName then selected = row end
			end
		end
	end

	for row, item in pairs(browser.types) do
		if counts[item.name] > 1 then
			labels[row] = labels[row] .. " [" .. item.resource .. "]"
		end
	end

	browser.setCategories(gui.browser, guiGetSize(gui.search, false), labels, selected)
	browser.prepareSearch()
end
