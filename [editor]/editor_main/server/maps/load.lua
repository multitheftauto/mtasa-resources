local definitionState = EditorState.definitions
local mapState = EditorState.map

local opening = false

function isEditorOpeningResource()
	return opening
end

local function finishOpen(job)
	local old = mapState.container
	mapState.container, job.staging = job.staging, nil
	mapState.name = job.name
	doSaveNewMapSettings(job.settings, true)
	resetEditorHistory()
	destroyElement(old)
	restoreAllWorldModels()
	for _, element in ipairs(getElementChildren(mapState.container, "removeWorldObject")) do
		MapIO.updateWorldObject(element, removeWorldModel)
	end
	if job.prepared then reloadEDFDefinitions(definitionState.select(job.definitions), true) end
	triggerClientEvent(root, "syncMapSettings", root, mapState.settings, true)
	local elapsed = math.floor(getTickCount() - job.started)
	if job.onStart then
		mapState.name = MapIO.dumpResource
		outputConsole("Loaded map in " .. elapsed .. " ms")
	else
		local playerName = "No longer connected player"
		if isElement(job.player) then
			triggerClientEvent(job.player, "saveloadtest_return", job.player, "open", true)
			playerName = stripHexCode(getPlayerName(job.player))
		end
		local message = playerName .. " opened map " .. job.name .. ". (opening took " .. elapsed .. " ms)"
		editor_gui.outputMessage(message, root, 255, 0, 0)
		outputConsole(message)
	end

	for _, object in ipairs(getElementsByType("object", mapState.container)) do
		setElementCollisionsEnabled(object, true)
	end
	mapState.lastTestGamemodeName = nil
	triggerEvent("onMapOpened", mapState.container, job.resource)
	if job.onStart then MapIO.onDumpLoaded() end
end

local function loadFiles(job)
	job.settings = mapState.readSettings(job.resource)
	if not job.settings then return false end
	job.staging = createElement("mapContainer")
	if not job.staging then return false end

	-- Release IDs temporarily so references resolve within the incoming map.
	for _, element in ipairs(getElementChildren(mapState.container)) do
		local id = getElementID(element)
		if id and id ~= "" then
			job.ids[element] = id
			setElementID(element, "")
		end
	end

	local maps, seen = {}, {}
	for _, path in ipairs(job.files) do
		local node = xmlLoadFile(":" .. job.name .. "/" .. path)
		if not node then return false end
		local names = xmlNodeGetAttribute(node, "edf:definitions")
		if names then
			job.definitions = job.definitions or {}
			for _, name in ipairs(split(names, 44)) do
				if not seen[name] then table.insert(job.definitions, name) end
				seen[name] = true
			end
		end
		local element = loadMapData(node, job.staging, false)
		xmlUnloadFile(node)
		if not element then return false end
		table.insert(maps, element)
	end
	if job.definitions then
		local ready
		ready, job.prepared = definitionState.prepare(job.definitions)
		if not ready then return false end
	end
	for _, element in ipairs(maps) do
		local count = #getElementChildren(element)
		mapState.flattenedCount = 0
		if count > 500 then triggerClientEvent(root, "saveLoadProgressBar", root, 0, count) end
		if not flattenTree(element, job.staging) then return false end
		destroyElement(element)
	end
	-- Let newly created elements settle before syncing map settings.
	coroutine.yield()
	finishOpen(job)
	return true
end

function openResource(resourceName, onStart)
	if opening then return end
	if client and not isPlayerAllowedToDoEditorAction(client, "load") then
		editor_gui.outputMessage("You don't have permissions to load another map!", client, 255, 0, 0)
		return
	end
	if isEditorSaving() then
		editor_gui.outputMessage("Cannot open a map while a save is in progress", client, 255, 0, 0)
		return
	end

	local resource = getResourceFromName(resourceName)
	local files = resource and getResourceFiles(resource, "map")
	if not files or #files == 0 then
		if onStart then return false end
		if client then triggerClientEvent(client, "saveloadtest_return", client, "open", false) end
		editor_gui.outputMessage("Unable to open " .. tostring(resourceName), root, 255, 0, 0, 5000)
		return false
	end

	local job = {
		ids = {}, resource = resource, name = getResourceName(resource), files = files,
		player = client or source, onStart = onStart, started = getTickCount(),
	}
	opening = true
	editor_gui.outputMessage("Opening map " .. job.name .. "...", root, 0, 0, 255, 600000)

	MapIO.run(loadFiles, 50, function(ok, loaded)
		if not ok or not loaded then
			if isElement(job.staging) then destroyElement(job.staging) end
			for element, id in pairs(job.ids) do
				if isElement(element) then setElementID(element, id) end
			end
			if job.prepared then reloadEDFDefinitions(definitionState.catalog, true) end
			if isElement(job.player) then
				triggerClientEvent(job.player, "saveloadtest_return", job.player, "open", false)
			end
			editor_gui.outputMessage("Unable to load " .. job.name, root, 255, 0, 0, 5000)
		end
		mapState.flattenedCount = 0
		triggerClientEvent(root, "saveLoadProgressBar", root, true)
		opening = false
	end, job)
	-- A failed read of an existing dump must not trigger creation over that dump.
	if onStart then return true end
end
addEventHandler("openResource", root, function(name) openResource(name, false) end)
