local toolbar = GUIState.toolbar
local resources = {}
local index = 1

function toolbar.updateResources()
	resources = {}
	for name in pairs(GUIState.definitions.elements) do
		if name ~= "editor_main" then table.insert(resources, name) end
	end
	table.sort(resources)
	if GUIState.definitions.elements.editor_main then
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
	for icon, item in pairs(toolbar.elementIcons) do
		guiSetVisible(icon, item.resource == toolbar.resource)
	end
	-- Allow further scrolling, but don't dispatch clicks to the previous EDF.
	toolbar.currentButton = false
	toolbar.updateResourceLabel(true)
end
