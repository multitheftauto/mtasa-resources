local browser = GUIState.browser
local gui = browser.gui

local catalogs = {
	objectID = {kind = "object", file = getResourceConfig("client/browser/objects.xml")},
	skinID = {kind = "skin", file = getResourceConfig("client/browser/skins.xml")},
	vehicleID = {kind = "vehicle", file = getResourceConfig("client/browser/vehicles.xml")},
}

-- Subcategories share their rows with their parents, in XML order.
local function readGroup(node, kind, catalog, depth)
	local items = {}
	for _, child in ipairs(xmlNodeGetChildren(node)) do
		local tag = xmlNodeGetName(child)
		if tag == kind then
			local data = xmlNodeGetAttributes(child)
			local name = data.name or (kind == "vehicle" and getVehicleNameFromModel(tonumber(data.model))) or data.model
			local text = (name .. "," .. (data.keywords or "")):lower()
			items[#items + 1] = {name, data.model, search = text}
		elseif catalog and tag == "group" then
			local index = #catalog.labels + 1
			catalog.labels[index] = string.rep("|  ", depth) .. "|--" .. xmlNodeGetAttribute(child, "name")
			local group = readGroup(child, kind, catalog, depth + 1)
			catalog.groups[index] = group
			for _, item in ipairs(group) do items[#items + 1] = item end
		end
	end
	return items
end

local path = "client/browser/favourites.xml"
local file = xmlLoadFile(path) or xmlCreateFile(path, "favourite")
local lastClick

local function save()
	if not xmlSaveFile(file) then
		outputDebugString("[editor_gui] ERROR: Failed to save favourites.xml", 1)
	end
end

local function reloadFavourites()
	browser.categories[2] = file and readGroup(file, browser.kind) or {}
end

local function findFavourite(model)
	for _, node in ipairs(xmlNodeGetChildren(file)) do
		if xmlNodeGetName(node) == browser.kind and xmlNodeGetAttribute(node, "model") == model then
			return node
		end
	end
end

function browser.toggleFavourite()
	if not file or not browser.session then return end
	local row = gui.list:getSelectedText()
	if not row or not tonumber(row[2]) then return end
	-- The shared list can report the same right click more than once.
	local now = getTickCount()
	if lastClick and now - lastClick < 500 then return end
	lastClick = now

	local name, model = row[1], tostring(row[2])
	local existing = findFavourite(model)
	if existing then
		xmlDestroyNode(existing)
	else
		local node = xmlCreateChild(file, browser.kind)
		xmlNodeSetAttribute(node, "model", model)
		xmlNodeSetAttribute(node, "name", name)
		xmlNodeSetAttribute(node, "keywords", "")
	end
	save()
	reloadFavourites()
	if gui.dropdown:getRow() == 2 then browser.prepareSearch() end
	local action = existing and " removed from favourites." or " added to favourites."
	outputMessage(browser.kind:gsub("^%l", string.upper) .. " '" .. name .. "'" .. action, 50, 255, 50)
end

addEventHandler("onClientResourceStop", resourceRoot, function()
	if file then
		save()
		xmlUnloadFile(file)
	end
end)

function browser.loadCatalog(elementType, category)
	local catalog = catalogs[elementType]
	if not catalog or not catalog.file then return false end
	if not catalog.groups then
		catalog.labels = {"All Categories", "Favourites"}
		catalog.groups = {}
		catalog.groups[1] = readGroup(catalog.file, catalog.kind, catalog, 1)
	end
	browser.elementType = elementType
	browser.kind = catalog.kind
	browser.categories = catalog.groups
	reloadFavourites()

	if gui.dropdown then gui.dropdown:destroy() end
	local width = GUIState.screenX * 0.25
	gui.dropdown = editingControl.dropdown:create{
		x = 12, y = 25, width = width, height = 20, dropWidth = width, dropHeight = 200,
		relative = false, parent = gui.window, rows = catalog.labels,
	}
	gui.dropdown:setValue(browser.categories[category] and category or 1)
	return true
end

addEventHandler("onClientDropDownSelect", root, function()
	if browser.session and source == gui.dropdown.GUI.gridlist then
		browser.prepareSearch()
	end
end)
