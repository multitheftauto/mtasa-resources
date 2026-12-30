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
			local model = tonumber(data.model)
			if model then
				local name = data.name or (kind == "vehicle" and getVehicleNameFromModel(model)) or data.model
				local text = (name .. "," .. (data.keywords or "")):lower()
				if catalog then catalog.search[model] = catalog.search[model] or text end
				items[#items + 1] = {name, data.model, search = text}
			end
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
local file = xmlLoadFile(path)
if not file and not fileExists(path) then file = xmlCreateFile(path, "favourite") end
local dirty = false

local function save()
	dirty = not xmlSaveFile(file)
	if dirty then
		outputMessage("Could not save favourites. Changes are only in memory.", 255, 0, 0)
	end
	return not dirty
end

local function reloadFavourites()
	local items = file and readGroup(file, browser.kind) or {}
	-- Older favourites stored only the name and model. Use live catalog keywords.
	local catalog = catalogs[browser.elementType]
	for _, item in ipairs(items) do
		local original = catalog.search[tonumber(item[2])]
		if original then item.search = item.search .. "," .. original end
	end
	browser.categories[2] = items
end

local function findFavourite(model)
	for _, node in ipairs(xmlNodeGetChildren(file)) do
		if xmlNodeGetName(node) == browser.kind and xmlNodeGetAttribute(node, "model") == model then
			return node
		end
	end
end

function browser.toggleFavourite()
	if not browser.session then return end
	if not file then return outputMessage("Could not open favourites.xml.", 255, 0, 0) end
	browser.flushSearch()
	local row = gui.list:getSelectedText()
	if not row or not tonumber(row[2]) then return end
	local name, model = row[1], tostring(row[2])
	local existing = findFavourite(model)
	if existing then
		if not xmlDestroyNode(existing) then return outputMessage("Could not remove favourite.", 255, 0, 0) end
	else
		local node = xmlCreateChild(file, browser.kind)
		if not node or not xmlNodeSetAttribute(node, "model", model) or not xmlNodeSetAttribute(node, "name", name) then
			if node then xmlDestroyNode(node) end
			return outputMessage("Could not add favourite.", 255, 0, 0)
		end
	end
	local saved = save()
	reloadFavourites()
	if gui.dropdown:getRow() == 2 then browser.prepareSearch() end
	if not saved then return end
	local action = existing and " removed from favourites." or " added to favourites."
	outputMessage(browser.kind:gsub("^%l", string.upper) .. " '" .. name .. "'" .. action, 50, 255, 50)
end

addEventHandler("onClientResourceStop", resourceRoot, function()
	if file then
		if dirty then save() end
		xmlUnloadFile(file)
	end
end)

local function getCatalog(elementType)
	local catalog = catalogs[elementType]
	if not catalog or not catalog.file then return false end
	if not catalog.groups then
		catalog.labels = {"All Categories", "Favourites"}
		catalog.groups, catalog.search = {}, {}
		catalog.groups[1] = readGroup(catalog.file, catalog.kind, catalog, 1)
	end
	return catalog
end

function browser.objectSearch()
	local catalog = getCatalog("objectID")
	return catalog and catalog.search or {}
end

function browser.loadCatalog(elementType, category)
	local catalog = getCatalog(elementType)
	if not catalog then return false end
	browser.elementType = elementType
	browser.kind = catalog.kind
	browser.categories = catalog.groups
	reloadFavourites()

	local selected = browser.categories[category] and category or 1
	browser.setCategories(gui.window, guiGetSize(gui.search, false), catalog.labels, selected)
	return true
end
