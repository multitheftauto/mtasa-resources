local browser = GUIState.browser
local gui = browser.gui

local path = "client/browser/favourites.xml"
local file = xmlLoadFile(path) or xmlCreateFile(path, "favourite")
local lastClick

local function save()
	if not xmlSaveFile(file) then
		outputDebugString("[editor_gui] ERROR: Failed to save favourites.xml", 1)
	end
end

function browser.loadFavourites()
	return file and browser.cacheElements(file, browser.kind) or {}
end

local function findFavourite(model)
	for _, node in ipairs(xmlNodeGetChildren(file)) do
		if xmlNodeGetName(node) == browser.kind and xmlNodeGetAttribute(node, "model") == model then
			return node
		end
	end
end

function toggleFavourite(gridlist)
	if not file or not browser.enabled or gridlist ~= gui.list.gridlist then return end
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
	browser.categories[2] = browser.loadFavourites()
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
