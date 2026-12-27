local browser = GUIState.currentElements
local gui = browser.gui

local function matches(element, resource, dimension)
	if browser.ignored[element] or isElementLocal(element) then return false end
	if getElementDimension(element) ~= dimension or editor_main.isEditorElement(element) then return false end
	if edf.edfGetParent(element) ~= element then return false end
	local creator = edf.edfGetCreatorResource(element)
	local name = creator and getResourceName(creator)
	return name == resource or (name == "edf" and resource == "editor_main")
end

local function formatRow(element, kind)
	local id = tostring(getElementID(element))
	if kind == "object" or kind == "vehicle" or kind == "ped" then
		local model = getElementData(element, "model") or getElementModel(element) or "Unknown"
		return id .. " [" .. model .. "]"
	end
	return id
end

function browser.prepareSearch()
	browser.clearIsolation()
	local dimension = editor_main.getWorkingDimension()
	local query = guiGetText(gui.search)
	query = query == "Search..." and "" or string.lower(query)
	local rows = {}
	browser.results = {}
	for row, item in pairs(browser.types) do
		if browser.row == 1 or browser.row == row then
			for _, element in ipairs(getElementsByType(item.name)) do
				if matches(element, item.resource, dimension) then
					local text = formatRow(element, item.name)
					if query == "" or string.find(string.lower(text), query, 1, true) then
						table.insert(rows, text)
						table.insert(browser.results, element)
					end
				end
			end
		end
	end
	gui.gridlist:setRows(rows)
end
