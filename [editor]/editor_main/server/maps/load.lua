local definitionState = EditorState.definitions
local mapState = EditorState.map

local opening = false

function isEditorOpeningResource()
	return opening
end

local function loadDefinitions(mapNode)
	local usedDefinitions = xmlNodeGetAttribute(mapNode, "edf:definitions")
	if usedDefinitions then
		local newEDF = definitionState.catalog
		-- define all EDFs as available
		for _, definition in ipairs(newEDF.addedEDF) do
			table.insert(newEDF.availEDF, definition)
		end
		-- The map specifies a set of EDF to load
		newEDF.addedEDF = split(usedDefinitions, 44)
		--  Remove the added EDFs from the available
		table.subtract(newEDF.availEDF, newEDF.addedEDF)
		-- Un/Load the necessary definitions
		reloadEDFDefinitions(newEDF,true)
	end
end

local function removeWorldObjects(mapElement)
	for _, element in ipairs ( getElementChildren ( mapElement, "removeWorldObject" ) ) do
		local model = getElementData ( element, "model" )
		local lodModel = getElementData ( element, "lodModel" )
		local posX = getElementData ( element, "posX" )
		local posY = getElementData ( element, "posY" )
		local posZ = getElementData ( element, "posZ" )
		local interior = getElementData ( element, "interior" )
		local radius = getElementData ( element, "radius" )
		removeWorldModel ( model, radius, posX, posY, posZ, interior )
		removeWorldModel ( lodModel, radius, posX, posY, posZ, interior )
	end
end

local function finishOpen(job)
	mapState.name = job.name
	passNewMapSettings()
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

	for _, object in ipairs(getElementsByType("object")) do
		setElementCollisionsEnabled(object, true)
	end
	mapState.lastTestGamemodeName = nil
	triggerEvent("onMapOpened", mapState.container, job.resource)
	if job.onStart then MapIO.onDumpLoaded() end
end

local function loadFiles(job)
	for _, path in ipairs(job.files) do
		local node = xmlLoadFile(":" .. job.name .. "/" .. path)
		if not node then return false end
		loadDefinitions(node)
		local element = loadMapData(node, mapState.container, false)
		xmlUnloadFile(node)
		if not element then return false end
		job.element = element
		local count = #getElementChildren(element)
		mapState.flattenedCount = 0
		if count > 500 then
			triggerClientEvent(root, "saveLoadProgressBar", root, 0, count)
		end
		removeWorldObjects(element)
		flattenTree(element, mapState.container)
		destroyElement(element)
		job.element = nil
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
		resource = resource, name = getResourceName(resource), files = files,
		player = client or source, onStart = onStart, started = getTickCount(),
	}
	opening = true
	resetEditorHistory()
	for _, child in ipairs(getElementChildren(mapState.container)) do
		destroyElement(child)
	end
	restoreAllWorldModels()
	editor_gui.outputMessage("Opening map " .. job.name .. "...", root, 0, 0, 255, 600000)

	MapIO.run(loadFiles, 50, function(ok, loaded)
		if not ok or not loaded then
			if isElement(job.element) then destroyElement(job.element) end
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
addEventHandler("openResource", root, openResource)
