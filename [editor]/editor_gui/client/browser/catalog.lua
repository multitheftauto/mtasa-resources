local browser = GUIState.browser
local gui = browser.gui

local catalogs = {
	objectID = {kind = "object", file = getResourceConfig("client/browser/objects.xml")},
	skinID = {kind = "skin", file = getResourceConfig("client/browser/skins.xml")},
	vehicleID = {kind = "vehicle", file = getResourceConfig("client/browser/vehicles.xml")},
}

local function appendGroups(node, labels, categories, depth)
	for name, group in pairs(node) do
		if type(name) == "string" then
			table.insert(labels, string.rep("|  ", depth) .. "|--" .. name)
			table.insert(categories, group)
			appendGroups(group, labels, categories, depth + 1)
		end
	end
end

function browser.loadCatalog(elementType, category)
	local catalog = catalogs[elementType]
	if not catalog or not catalog.file then return false end
	catalog.items = catalog.items or cacheElements(catalog.file, catalog.kind)
	browser.elementType = elementType
	browser.kind = catalog.kind
	browser.categories = {catalog.items, browser.loadFavourites()}
	local labels = {"All Categories", "Favourites"}
	appendGroups(catalog.items, labels, browser.categories, 1)

	if gui.dropdown then gui.dropdown:destroy() end
	local width = GUIState.screenX * 0.25
	gui.dropdown = editingControl.dropdown:create{
		x = 12, y = 25, width = width, height = 20, dropWidth = width, dropHeight = 200,
		relative = false, parent = gui.window, rows = labels,
	}
	gui.dropdown:setValue(browser.categories[category] and category or 1)
	return true
end

addEventHandler("onClientDropDownSelect", root, function()
	if browser.enabled and source == gui.dropdown.GUI.gridlist then
		browser.prepareSearch()
	end
end)
