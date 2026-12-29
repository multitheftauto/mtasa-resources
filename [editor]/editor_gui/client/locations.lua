local window, nameField, worldField, bookmarkList, bookmarksXML
local coordinates = {}
local axes = {"x", "y", "z"}

local function invalid(message)
	exports.dialogs:messageBox("Bad value", message, false, "ERROR", "OK")
end

local function showPosition(x, y, z, world)
	coordinates[1]:setValue(x)
	coordinates[2]:setValue(y)
	coordinates[3]:setValue(z)
	worldField:setValue(world or 0)
end

local function validCoordinate(value)
	return value and math.abs(value) < math.huge
end

local function readPosition()
	local position = {}
	for i, axis in ipairs(axes) do
		local value = coordinates[i]:getValue()
		if not validCoordinate(value) then return invalid('Invalid "' .. axis .. ' position" specified') end
		position[i] = value
	end
	position[4] = worldField:getValue() or 0
	worldField:setValue(position[4])
	return unpack(position)
end

local function go()
	local x, y, z, world = readPosition()
	if not x then return end
	local cx, cy, cz, lx, ly, lz, roll, fov = getCameraMatrix()
	cancelAutoSnap()
	editor_main.setWorkingInterior(world)
	-- Translate the camera and its target together to preserve the view direction.
	setCameraMatrix(x, y, z, x + (lx - cx), y + (ly - cy), z + (lz - cz), roll, fov)
end

local function dumpPosition()
	local x, y, z = getCameraMatrix()
	showPosition(x, y, z, editor_main.getWorkingInterior())
end

local function addRow(list, name)
	guiGridListSetItemText(list.grid, guiGridListAddRow(list.grid), 1, name, false, false)
end

local function selectedLocation(list)
	local row = guiGridListGetSelectedItem(list.grid)
	if row == -1 then return end
	local name = guiGridListGetItemText(list.grid, row, 1)
	return list.nodes[name], name, row
end

local function createList(tab, height, xml)
	local list = {grid = guiCreateGridList(0.02, 0.02, 0.96, height, true, tab), nodes = {}}
	guiGridListAddColumn(list.grid, "Location names", 0.85)
	local names = {}
	for _, node in ipairs(xml and xmlNodeGetChildren(xml) or {}) do
		if xmlNodeGetName(node) == "location" then
			local name = xmlNodeGetAttribute(node, "id")
			if name and not list.nodes[name] then names[#names + 1] = name end
			if name then list.nodes[name] = node end
		end
	end
	table.sort(names)
	for _, name in ipairs(names) do addRow(list, name) end

	local function selectLocation()
		local node, name = selectedLocation(list)
		if not node then return end
		local data = xmlNodeGetAttributes(node)
		local x, y, z = tonumber(data.posX), tonumber(data.posY), tonumber(data.posZ)
		local world = tonumber(data.world or 0)
		if not (validCoordinate(x) and validCoordinate(y) and validCoordinate(z)
			and world and world >= 0 and world <= 255 and world % 1 == 0) then
			return invalid('Invalid location "' .. name .. '".')
		end
		guiSetText(nameField, name)
		showPosition(x, y, z, world)
		return true
	end
	addEventHandler("onClientGUIClick", list.grid, selectLocation, false)
	addEventHandler("onClientGUIDoubleClick", list.grid, function()
		if selectLocation() then go() end
	end, false)
	return list
end

local dirty

local function saveBookmarks()
	dirty = not xmlSaveFile(bookmarksXML)
	if dirty then outputMessage("Could not save bookmarks.", 255, 0, 0) end
end

local function writeBookmark(name, x, y, z, world)
	local node = xmlCreateChild(bookmarksXML, "location")
	if not node then return false end
	for key, value in pairs({id = name, posX = x, posY = y, posZ = z, world = world}) do
		if not xmlNodeSetAttribute(node, key, tostring(value)) then
			xmlDestroyNode(node)
			return false
		end
	end
	return node
end

local function addBookmark()
	local name = guiGetText(nameField)
	if name == "" then return invalid("No location name was specified!") end
	if bookmarkList.nodes[name] then return invalid('A location named "' .. name .. '" already exists!') end
	local x, y, z, world = readPosition()
	if not x then return end
	local node = bookmarksXML and writeBookmark(name, x, y, z, world)
	if not node then return outputMessage("Could not create bookmark.", 255, 0, 0) end
	bookmarkList.nodes[name] = node
	addRow(bookmarkList, name)
	saveBookmarks()
end

local function removeBookmark()
	local node, name, row = selectedLocation(bookmarkList)
	if not node then return end
	if not xmlDestroyNode(node) then return outputMessage("Could not remove bookmark.", 255, 0, 0) end
	bookmarkList.nodes[name] = nil
	guiGridListRemoveRow(bookmarkList.grid, row)
	saveBookmarks()
end

function createLocationsMenu()
	window = guiCreateWindow(GUIState.screenX / 2 - 320, GUIState.screenY / 2 - 180, 640, 360, "LOCATIONS", false)
	GUIState.locationsWindow = window
	guiSetVisible(window, false)
	guiWindowSetSizable(window, false)
	local tabs = guiCreateTabPanel(0.02388, 0.09444, 0.36, 0.81389, true, window)
	local presets = guiCreateTab("Preset", tabs)
	local bookmarks = guiCreateTab("Bookmarks", tabs)

	guiCreateLabel(276, 85, 70, 17, "name:", false, window)
	nameField = guiCreateEdit(353, 75, 245, 30, "", false, window)
	for i, axis in ipairs(axes) do
		local y = 99 + 30 * i
		guiCreateLabel(276, y + 11, 70, 17, axis .. " position:", false, window)
		coordinates[i] = editingControl.number:create{x = 353, y = y, width = 245, height = 30, maxLength = 30, parent = window}
	end
	guiCreateLabel(276, 246, 85, 17, "interior world:", false, window)
	worldField = editingControl.natural:create{max = 255, x = 386, y = 237, width = 61, height = 30, parent = window}

	bookmarksXML = xmlLoadFile("bookmarks.xml")
	if not bookmarksXML and not fileExists("bookmarks.xml") then
		bookmarksXML = xmlCreateFile("bookmarks.xml", "bookmarks")
		if bookmarksXML and writeBookmark("Grove Street", 2483, -1666, 21, 0) then saveBookmarks() end
	end
	if not bookmarksXML then outputMessage("Could not open bookmarks.", 255, 0, 0) end
	createList(presets, 0.96, getResourceConfig("client/presets.xml"))
	bookmarkList = createList(bookmarks, 0.85, bookmarksXML)

	local function button(label, handler, x, y, width, height, relative, parent)
		local control = guiCreateButton(x, y, width, height, label, relative, parent or window)
		addEventHandler("onClientGUIClick", control, handler, false)
	end
	button("Add", addBookmark, 0.02, 0.87, 0.47, 0.12, true, bookmarks)
	button("Remove", removeBookmark, 0.49, 0.87, 0.47, 0.12, true, bookmarks)
	button("Go!", go, 352, 290, 122, 26, false)
	button("Dump current position", dumpPosition, 457, 237, 142, 30, false)
	button("Close", function()
		guiSetInputEnabled(false)
		guiSetVisible(window, false)
		if dirty then saveBookmarks() end
	end, 0.780357142, 0.919444, 0.22857142, 0.05555555, true)
end
