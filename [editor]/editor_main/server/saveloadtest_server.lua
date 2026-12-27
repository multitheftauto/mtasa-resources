local definitionState = EditorState.definitions
local mapState = EditorState.map

local lastTimeQuickSaveCompleted
local g_restoreEDF, dumpTimer
local g_default_spawnmaponstart,g_default_spawnmapondeath,g_default_welcometextonstart
local failTest
local stopTestRequested = false
local testSettingsSaved = false
local testGamemode
local freeroamRes = getResourceFromName "freeroam"
local TEST_RESOURCE = "editor_test"
local DUMP_RESOURCE = "editor_dump"
local dumpInterval = get("dumpSaveInterval") and tonumber(get("dumpSaveInterval"))*1000 or 60000
local fileTypes = { "script","map","file","config","html" }
local specialFileTypes = { "script","file","config","html" }
local DESTROYED_ELEMENT_DIMENSION = getWorkingDimension() + 1

---
local openResourceCoroutine
local openingResource
local openingResourceName
local openingOnStart
local openingSource
local openingStartTick
local openingMapElement
local openingMapName
---
local quickSaveCoroutine
local saveResourceCoroutine
---
local lastTestGamemodeName

local function clearOpeningResourceState()
	openResourceCoroutine = nil
	openingResource       = nil
	openingResourceName   = nil
	openingOnStart        = nil
	openingSource         = nil
	openingStartTick      = nil
	openingMapElement     = nil
	openingMapName        = nil
end

local function clearSaveResourceState()
	saveResourceCoroutine = nil
end

local function clearQuickSaveState()
	quickSaveCoroutine = nil
end

local function resumeEditorCoroutine(editorCoroutine, clearState, ...)
	local testSave = editorCoroutine == saveResourceCoroutine and mapState.testPhase == "preparing"
	local success, result = coroutine.resume(editorCoroutine, ...)
	if ( not success ) then
		clearState()
	end
	if testSave and (not success or coroutine.status(editorCoroutine) == "dead" and mapState.testPhase == "preparing") then
		failTest("Could not save the test resource.")
	end
	return success, result
end

addEvent ( "onNewMap" )
addEvent ( "onMapOpened" )
addEvent ( "openResource", true )
addEvent ( "saveResource", true )
addEvent ( "testResource", true )
addEvent ( "newResource", true )
addEvent ( "quickSaveResource", true )

addEventHandler ( "onResourceStart", resourceRoot,
	function()
		refreshResources(false)
		setOcclusionsEnabled ( false )
		restoreAllWorldModels ( )
		destroyElement( root )
		mapState.container = createElement("mapContainer")
		setTimer(startUp, 1000, 1)
	end
)

function startUp()
	local enabled = getBool("enableDumpSave", true)
	if ( enabled ) then
		if ( not openResource(DUMP_RESOURCE, true) ) then
			outputConsole("Could not open dump. Creating new dump.")
			saveResource(DUMP_RESOURCE, false)
		else
			if #getElementsByType("player") > 0 then
				editor_gui.outputMessage("On-Exit-Save has loaded the most recent backup of the previously loaded map. Use 'new' to start a new map.", root, 255, 255, 0, 20000)
			else
				addEventHandler("onPlayerJoin", root, onJoin)
			end
		end
		dumpTimer = setTimer(maybeDumpSave, dumpInterval, 0)
	end
	for i,player in ipairs(getElementsByType("player")) do
		local account = getPlayerAccount(player)
		if account then
			local accountName = getAccountName(account)
			local adminGroups = split(get("admingroup") or "Admin",string.byte(','))
			for _,name in ipairs(adminGroups) do
				local group = aclGetGroup(name)
				if group then
					for i2,obj in ipairs(aclGroupListObjects(group)) do
						if obj == 'user.' .. accountName or obj == 'user.*' then
							triggerClientEvent(player, "enableServerSettings", player, enabled, dumpInterval/1000)
						end
					end
				end
			end
		end
	end
end

addCommandHandler("savedump",
	function()
		dumpSave()
	end
)

function onJoin()
	editor_gui.outputMessage("On-Exit-Save has loaded the most recent backup of the previously loaded map. Use 'new' to start a new map.", source, 255, 255, 0, 20000)
	removeEventHandler("onPlayerJoin", root, onJoin)
end

addEventHandler("newResource", root,
	function()
		if ( client and not isPlayerAllowedToDoEditorAction(client, "newMap") ) then
			editor_gui.outputMessage ("You don't have permissions to start a new map!", client,255,0,0)
			return
		end
		if ( isEditorSaving() or isEditorOpeningResource() ) then
			editor_gui.outputMessage ("Cannot create a new map while another is being saved or loaded", client, 255, 0, 0)
			return
		end

		if ( mapState.name ) then
			local currentMap = getResourceFromName ( mapState.name )
			if ( currentMap ) then
				stopResource ( currentMap )
				mapState.name = DUMP_RESOURCE
			end
		end
		for index, child in ipairs(getElementChildren(mapState.container)) do
			destroyElement(child)
		end
		restoreAllWorldModels ( )
		passDefaultMapSettings()
		triggerClientEvent ( client, "saveloadtest_return", client, "new", true )
		triggerEvent("onNewMap", resourceRoot)
		dumpSave()
		editor_gui.outputMessage(stripHexCode(getPlayerName(client)).." started a new map.", root, 255, 0, 0)

		resetEditorHistory()

		lastTestGamemodeName = nil
	end
)

function handleOpenResource()
	if ( not openResourceCoroutine ) then
		return
	end
	local status = coroutine.status(openResourceCoroutine)
	if ( status == "suspended" ) then
		local success = resumeEditorCoroutine(openResourceCoroutine, clearOpeningResourceState)
		if ( not success ) then
			return
		end
	elseif ( status == "dead" ) then
		destroyElement ( openingMapElement )
		mapState.name = openingResourceName
		passNewMapSettings()
		if ( not openingOnStart ) then
			local playerName = "No longer connected player"
			if (isElement(openingSource)) then
				triggerClientEvent ( openingSource, "saveloadtest_return", openingSource, "open", true )
				playerName = getPlayerName ( openingSource )
				playerName = stripHexCode( playerName )
			end
			local outputStr = playerName.." opened map "..tostring(openingResourceName)..". (opening took "..math.floor(getTickCount() - openingStartTick).." ms)"
			editor_gui.outputMessage ( outputStr, root, 255, 0, 0 )
			outputConsole ( outputStr )
			dumpSave()
		else
			mapState.name = openingMapName
			outputConsole ( "Loaded map in "..math.floor(getTickCount()-openingStartTick).." ms" )
		end

		-- Make sure all just loaded objects have collisions so they can be selected
		for i, obj in pairs(getElementsByType("object")) do
			setElementCollisionsEnabled(obj, true)
		end

		resetEditorHistory()

		lastTestGamemodeName = nil

		triggerEvent("onMapOpened", mapState.container, openingResource)
		mapState.flattenedCount = 0
		triggerClientEvent(root, "saveLoadProgressBar", root, true)

		clearOpeningResourceState()
		return
	end
	setTimer(handleOpenResource,50,1)
end

function isEditorOpeningResource()
	return openingResource and true
end

function isEditorSaving()
	if ( quickSaveCoroutine or saveResourceCoroutine ) then
		return true
	end
	return false
end

function openResource( resourceName, onStart )
	if ( isEditorOpeningResource() ) then
		return
	end

	if ( client and not isPlayerAllowedToDoEditorAction(client, "load") ) then
		editor_gui.outputMessage ("You don't have permissions to load another map!", client,255,0,0)
		return
	end

	if ( isEditorSaving() ) then
		editor_gui.outputMessage ("Cannot save while another save is in progress", client,255,0,0)
		return
	end

	--need to clear undo/redo history!
	local returnValue
	local map = getResourceFromName ( resourceName )
	if ( map ) then
	
		local maps, mapsErr = getResourceFiles ( map, "map" )
		local mapName = DUMP_RESOURCE

		if (not maps or #maps == 0) then
			if (openingSource) then
				triggerClientEvent ( openingSource, "saveloadtest_return", openingSource, "open", false )
			end
			editor_gui.outputMessage ( "Unable to open "..tostring(resourceName).." ("..tostring(mapsErr)..")", root, 255, 0, 0, 5000)
			return false
		end

		for index,child in ipairs(getElementChildren(mapState.container)) do
			destroyElement(child)
		end

		restoreAllWorldModels ( )
		openingOnStart      = onStart
		openingResourceName = resourceName
		openingSource       = client or source
		openingResource     = map
		openingStartTick    = getTickCount()

		editor_gui.outputMessage ( "Opening map "..tostring(openingResourceName).."...", root,0,0,255,600000)
		if (openingSource) then
			triggerClientEvent ( openingSource, "saveloadtest_return", openingSource, "open", true )
		end

		for key,mapPath in ipairs(maps) do
			local mapNode = xmlLoadFile ( ':' .. getResourceName(map) .. '/' .. mapPath )
			-- read the definitions that are used in the map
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
			local mapElement = loadMapData ( mapNode, mapState.container, false )
			openingMapElement = mapElement
			-- Map may take a while to load so show loading bar
			if (#getElementChildren(mapElement) > 500) then
				triggerClientEvent(root, "saveLoadProgressBar", root, 0, #getElementChildren(mapElement))
			end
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
			openResourceCoroutine = coroutine.create(flattenTree)
			setTimer(handleOpenResource,50,1)
			if ( not resumeEditorCoroutine(openResourceCoroutine, clearOpeningResourceState, mapElement,mapState.container) ) then
				xmlUnloadFile(mapNode)
				return false
			end
			xmlUnloadFile(mapNode)
		end

		returnValue = true
		if onStart then
			openingMapName = mapName
		end
	else
		returnValue = false
	end
	if onStart then
		return returnValue
	end
end
addEventHandler ( "openResource", root, openResource )

---Save

function saveResource(resourceName, test, directory)
	if ( client and not isPlayerAllowedToDoEditorAction(client, "saveAs") ) then
		editor_gui.outputMessage ("You don't have permissions to save the map!", client,255,0,0)
		return false
	end
	if ( isEditorOpeningResource() ) then
		triggerClientEvent ( client, "saveloadtest_return", client, "save", false, resourceName,
		"You cannot save while a map is being opened" )
		return false
	end
	if ( isEditorSaving() ) then
		triggerClientEvent ( client, "saveloadtest_return", client, "save", false, resourceName,
		"You cannot save while another save or load is in progress" )
		return false
	end
	saveOrganizationalDirectory ( directory )
	saveResourceCoroutine = coroutine.create(saveResourceCoroutineFunction)
	resumeEditorCoroutine(saveResourceCoroutine, clearSaveResourceState, resourceName, test, client, client)
end
addEventHandler ( "saveResource", root, saveResource )

function saveOrganizationalDirectory(directory)
	if (type(directory) ~= 'string') or (utf8.len(directory) == 0) then
		directory = 'none'
	else
		directory = '[' .. directory .. ']'
	end
	return set('*editor_main.mapResourceOrganizationalDirectory', directory)
end

local specialSyncers = {
	position = function() end,
	rotation = function() end,
	scale = function(element) return edf.edfGetElementScale(element) end,
	dimension = function(element) return getElementData(element, "me:dimension") or 0 end,
	interior = function(element) return edf.edfGetElementInterior(element) end,
	alpha = function(element) return edf.edfGetElementAlpha(element) end,
	parent = function(element) return getElementData(element, "me:parent") end,
}

function saveResourceCoroutineFunction ( resourceName, test, theSaver, client, gamemodeName )
	local iniTick = getTickCount()
	if ( mapState.name ) then
		if ( string.lower(mapState.name) == string.lower(resourceName) ) then
			saveResourceCoroutine = nil
			quickSave(true, false, client)
			return
		end
	end
	local resource = getResourceFromName ( resourceName )
	local metaNodes = {}
	if ( resource ) then
		--Clear out old files from the resource
		if (not mapmanager.isMap ( resource )) then
			if (client) then
				triggerClientEvent ( client, "saveloadtest_return", client, "save", false, resourceName,
				"You cannot overwrite non-map resources." )
			end
			saveResourceCoroutine = nil
			return false
		end
		backupMapFiles( resourceName )
		for i,fileType in ipairs(fileTypes) do
			local files, err = getResourceFiles(resource, fileType)
			if (err and err == "no meta") then
				triggerClientEvent ( client, "saveloadtest_return", client, "save", false, resourceName,
				"The target resource is damaged and has no meta.xml remove the resource and use refresh" )
				saveResourceCoroutine = nil
				return false
			end
			if (err and err == "no resource") then
				triggerClientEvent ( client, "saveloadtest_return", client, "save", false, resourceName,
				"The target resource doesn't exist" )
				refreshResources(false)
				saveResourceCoroutine = nil
				return false
			end
			if (not files) then
				triggerClientEvent ( client, "saveloadtest_return", client, "save", false, resourceName,
				"Could not overwrite resource, the target resource may be corrupt." )
				saveResourceCoroutine = nil
				return false
			end
			for j,filePath in ipairs(files) do
				if not removeEditorResourceFile ( resource, filePath, fileType ) then
					triggerClientEvent ( client, "saveloadtest_return", client, "save", false, resourceName,
					"Could not overwrite resource.  The map resource may be in .zip format." )
					saveResourceCoroutine = nil
					return false
				end
			end
		end
	else
		local mapResourceOrganizationalDirectory = get("mapResourceOrganizationalDirectory") ~= "none" and get("mapResourceOrganizationalDirectory") or nil
		if mapResourceOrganizationalDirectory then
			if string.match(mapResourceOrganizationalDirectory,"%[(%a+)%]") then
				resource = createResource ( resourceName, mapResourceOrganizationalDirectory )
			else
				outputDebugString( "Invalid map base directory. Please enter a name with [brackets].", 2 )
				resource = createResource ( resourceName )
			end
		else
			resource = createResource ( resourceName )
		end
		if not resource then
			triggerClientEvent ( client, "saveloadtest_return", client, "save", false, resourceName,
			"Could not create resource.  The resource directory may exist already or be invalid" )
			saveResourceCoroutine = nil
			return
		end
	end
	if ( mapState.name ) and ( mapState.name ~= resourceName ) then
		metaNodes = copyResourceFiles ( getResourceFromName(mapState.name), resource )
	end
	local xmlNode = createEditorMapFile ( resource, resourceName..".map" )
	local elementChildren = {}
	local rootElements = {}
	local usedResources = {}
	local tick = getTickCount()
	local showSaveWarningOnce = false
	for i, element in ipairs(getElementChildren(mapState.container)) do --Find parents to start with
		--ignore representations and destroyed elements
		if not edf.edfIsRepresentation(element) and getElementDimension(element) ~= DESTROYED_ELEMENT_DIMENSION then
			local parent = getElementData ( element, "me:parent" )
			if not parent or getElementType(parent) == "map" then
				table.insert ( rootElements, element )
				elementChildren[element] = elementChildren[element] or {}
			else
				elementChildren[element] = elementChildren[element] or {}
				elementChildren[parent] = elementChildren[parent] or {}
				table.insert ( elementChildren[parent], element )
			end

			local creatorResource = getResourceName(edf.edfGetCreatorResource(element))
			usedResources[creatorResource] = true
		end
		if (getTickCount() > tick + 200) or ( EditorState.debugLoadSave and i < 40 ) then
			setTimer(function()
				local status = saveResourceCoroutine and coroutine.status(saveResourceCoroutine)
				if ( status == "suspended" ) then
					resumeEditorCoroutine(saveResourceCoroutine, clearSaveResourceState)
				elseif ( status == "dead" ) then
					saveResourceCoroutine = nil
				end
			end, 200, 1)
			if (not showSaveWarningOnce and iniTick < getTickCount() - 3000) then
				editor_gui.outputMessage("The map is being saved... (this could take a while)", root, 255, 0, 0)
				showSaveWarningOnce = true
			end
			coroutine.yield()
			tick = getTickCount()
		end
	end
	-- Loverly hack for race checkpoint scale
	if usedResources['race'] then
		usedResources['editor_main'] = true
	end
	-- Add EDF namespace
	xmlNodeSetAttribute(xmlNode, "xmlns:edf", "https://wiki.multitheftauto.com/wiki/Resource:Editor/EDF")
	-- Save in the map node the used definitions
	local usedDefinitions = ""
	for resource2 in pairs(usedResources) do
		usedDefinitions = usedDefinitions .. resource2 .. ","
	end
	if usedDefinitions ~= "" then
		usedDefinitions = string.sub(usedDefinitions, 1, #usedDefinitions - 1)
		xmlNodeSetAttribute(xmlNode, "edf:definitions", usedDefinitions)
	end
	tick = getTickCount()

	for i, element in ipairs(rootElements) do
		if (getTickCount() > tick + 200) or ( EditorState.debugLoadSave and i < 40 ) then
			setTimer(function()
				local status = saveResourceCoroutine and coroutine.status(saveResourceCoroutine)
				if ( status == "suspended" ) then
					resumeEditorCoroutine(saveResourceCoroutine, clearSaveResourceState)
				elseif ( status == "dead" ) then
					saveResourceCoroutine = nil
				end
			end, 200, 1)
			coroutine.yield()
			tick = getTickCount()
		end
		local elementNode = createElementAttributesForSaving(xmlNode, element)
		dumpNodes ( elementNode, elementChildren[element], elementChildren )
	end

	local returnValue = xmlSaveFile(xmlNode)
	xmlUnloadFile(xmlNode)
	writeCustomScriptingExtension(resource, collectUsedObjectModels())
	clearResourceMeta ( resource, not test )
	local metaNode = xmlLoadFile ( ':' .. getResourceName(resource) .. '/' .. "meta.xml" )
	local metaSaved = dumpMeta ( metaNode, metaNodes, resource, resourceName..".map", test )
	xmlUnloadFile ( metaNode )
	if ( test ) then
		saveResourceCoroutine = nil
		if not returnValue or not metaSaved then
			return failTest("Could not save the test map or its metadata.")
		end
		beginTest(client, gamemodeName)
		return returnValue
	end
	if ( returnValue ) then
		mapState.name = resourceName
		if (theSaver) then
			editor_gui.outputMessage ( stripHexCode(getPlayerName(theSaver)).." saved to map resource \""..resourceName.."\".", root, 255, 0, 0 )
		end
	end
	if ( theSaver ) then
		triggerClientEvent ( theSaver, "saveloadtest_return", theSaver, "save", returnValue, resourceName )
	end
	dumpSave()
	outputConsole("Full saving of map complete in "..math.floor(getTickCount() - iniTick).." ms")
	saveResourceCoroutine = nil
	return returnValue
end

function quickSave(saveAs, dump, fromSaveAs)
	local client = fromSaveAs or client
	if ( client and not isPlayerAllowedToDoEditorAction(client, "save") ) then
		editor_gui.outputMessage("You don't have permissions to save the map!", client, 255, 0, 0)
		triggerClientEvent(client, "saveloadtest_return", client, "close", false)
		return
	end
	if ( isEditorSaving() ) then
		editor_gui.outputMessage("Cannot quick save while a save is in progress", client, 255, 0, 0)
		triggerClientEvent(client, "saveloadtest_return", client, "close", false)
		return
	end
	if ( isEditorOpeningResource() ) then
		editor_gui.outputMessage("Cannot quick save while a load is in progress", client, 255, 0, 0)
		triggerClientEvent(client, "saveloadtest_return", client, "close", false)
		return
	end
	quickSaveCoroutine = coroutine.create(quickSaveCoroutineFunction)
	resumeEditorCoroutine(quickSaveCoroutine, clearQuickSaveState, saveAs, dump, client)
end
addEventHandler("quickSaveResource", root, quickSave)

function quickSaveCoroutineFunction(saveAs, dump, client)
	doQuickSaveCoroutineFunction(saveAs, dump, client)
	lastTimeQuickSaveCompleted = getTickCount()
end

function doQuickSaveCoroutineFunction(saveAs, dump, client)
	if ( mapState.name ) then
		if not dump then
			backupMapFiles( mapState.name )
		end
		local tick = getTickCount()
		local iniTick = getTickCount()
		local resourceName = tostring(dump and DUMP_RESOURCE or mapState.name)
		local resource = getResourceFromName ( dump and DUMP_RESOURCE or mapState.name )
		local mapTable = getResourceFiles ( resource, "map" )
		if ( not mapTable ) then
			triggerClientEvent ( client, "saveloadtest_return", client, "save", false, mapState.name,
			"Could not overwrite resource, "..resourceName.." may be corrupt, consider deleting the resource." )
			quickSaveCoroutine = nil
			return false
		end
		for key, mapPath in ipairs(mapTable) do
			if ( not removeEditorResourceFile ( resource, mapPath, "map" ) ) then
				triggerClientEvent ( client, "saveloadtest_return", client, "save", false, mapState.name,
				"Could not overwrite resource. The "..resourceName.." may be in .zip format." )
				quickSaveCoroutine = nil
				return false
			end
		end
		clearResourceMeta ( resource, true )
		local xmlNode = createEditorMapFile ( resource, mapState.name..".map" )
		if ( not xmlNode ) then
			triggerClientEvent ( client, "saveloadtest_return", client, "quickSave", false, mapState.name )
			quickSaveCoroutine = nil
			return false
		end

		local elementChildren = {}
		local rootElements = {}
		local usedResources = {}
		local showSaveWarningOnce = false
		for i, element in ipairs(getElementChildren(mapState.container)) do  --Find parents to start with
			if (getTickCount() > tick + 200) or ( EditorState.debugLoadSave and i < 40 ) then
				setTimer(function()
					local status = quickSaveCoroutine and coroutine.status(quickSaveCoroutine)
					if ( status == "suspended" ) then
						resumeEditorCoroutine(quickSaveCoroutine, clearQuickSaveState)
					elseif ( status == "dead" ) then
						quickSaveCoroutine = nil
					end
				end, 200, 1)
				if (not showSaveWarningOnce and iniTick < getTickCount() - 3000) then
					editor_gui.outputMessage("The map is being saved... (this could take a while)", root,255,0,0)
					showSaveWarningOnce = true
				end
				coroutine.yield()
				tick = getTickCount()
			end
			-- Ignore representations and destroyed elements
			if ( not edf.edfIsRepresentation(element) and getElementDimension(element) ~= DESTROYED_ELEMENT_DIMENSION ) then
				local parent = getElementData ( element, "me:parent" )
				if ( not parent or getElementType(parent) == "map" ) then
					table.insert ( rootElements, element )
					elementChildren[element] = elementChildren[element] or {}
				else
					elementChildren[element] = elementChildren[element] or {}
					elementChildren[parent] = elementChildren[parent] or {}
					table.insert ( elementChildren[parent], element )
				end

				local creatorResource = getResourceName(edf.edfGetCreatorResource(element))
				usedResources[creatorResource] = true
			end
		end
		-- Loverly hack for race checkpoint scale
		if usedResources['race'] then
			usedResources['editor_main'] = true
		end
		-- Add EDF namespace
		xmlNodeSetAttribute(xmlNode, "xmlns:edf", "https://wiki.multitheftauto.com/wiki/Resource:Editor/EDF")
		-- Save in the map node the used definitions
		local usedDefinitions = ""
		for resource2 in pairs(usedResources) do
			usedDefinitions = usedDefinitions .. resource2 .. ","
		end
		if ( usedDefinitions ~= "" ) then
			usedDefinitions = string.sub(usedDefinitions, 1, #usedDefinitions - 1)
			xmlNodeSetAttribute(xmlNode, "edf:definitions", usedDefinitions)
		end
		for i, element in ipairs(rootElements) do
			if (getTickCount() > tick + 200) or ( EditorState.debugLoadSave and i < 40 ) then
				setTimer(function()
					local status = quickSaveCoroutine and coroutine.status(quickSaveCoroutine)
					if ( status == "suspended" ) then
						resumeEditorCoroutine(quickSaveCoroutine, clearQuickSaveState)
					elseif ( status == "dead" ) then
						quickSaveCoroutine = nil
					end
				end, 200, 1)
				if (not showSaveWarningOnce and iniTick < getTickCount() - 3000) then
					editor_gui.outputMessage("The map is being saved... (this could take a while)", root,255,0,0)
					showSaveWarningOnce = true
				end
				coroutine.yield()
				tick = getTickCount()
			end
			local elementNode = createElementAttributesForSaving(xmlNode, element)
			dumpNodes ( elementNode, elementChildren[element], elementChildren )
		end
		xmlSaveFile(xmlNode)
		xmlUnloadFile(xmlNode)
		local metaNode = xmlLoadFile ( ':' .. getResourceName(resource) .. '/' .. "meta.xml" )
		writeCustomScriptingExtension(resource, collectUsedObjectModels())
		dumpMeta ( metaNode, {}, resource, mapState.name..".map" )
		xmlUnloadFile ( metaNode )
		if ( not dump and mapState.name == DUMP_RESOURCE ) then
			editor_gui.loadsave_getResources("saveAs", client)
			quickSaveCoroutine = nil
			return
		end
		if ( saveAs ) then
			triggerClientEvent ( client, "saveloadtest_return", client, "save", true )
		end
		if ( not dump ) then
			editor_gui.outputMessage (stripHexCode(getPlayerName(client)).." saved the map.", root,255,0,0)
			dumpSave()
		end
	else
		-- No map is loaded, if not caused by auto save, ask the client to save as
		if (client) then
			editor_gui.loadsave_getResources("saveAs", client)
		end
	end
	quickSaveCoroutine = nil
end

function createElementAttributesForSaving(xmlNode, element)
	-- Create element subnode
	local elementNode = xmlCreateChild(xmlNode, getElementType(element))
	-- Add an ID attribute first off
	xmlNodeSetAttribute(elementNode, "id", getElementID(element))
	-- Dump raw properties from the getters
	local dataFields = definitionState.loaded[edf.edfGetCreatorResource(element)].elements[getElementType(element)].data
	for dataField, dataDefinition in pairs(dataFields) do
		if (dataField ~= "color1" and dataField ~= "color2" and dataField ~= "color3" and dataField ~= "color4") then
			local value
			if ( specialSyncers[dataField] ) then
				value = specialSyncers[dataField](element)
			else
				value = edf.edfGetElementProperty(element, dataField)
			end
			if type(value) == "number" or type(value) == "string" then
				if dataDefinition.persistDefault == true or dataDefinition.default ~= value then
					xmlNodeSetAttribute(elementNode, dataField, value )
				end
			end
		end
	end
	-- Dump properties to attributes
	local posSetX, posSetY, posSetZ = false, false, false
	for dataName, dataValue in orderedPairs(getMapElementData(element)) do
		if ( dataName == "position" ) then
			xmlNodeSetAttribute(elementNode, "posX", toAttribute(round(dataValue[1], 5)))
			xmlNodeSetAttribute(elementNode, "posY", toAttribute(round(dataValue[2], 5)))
			xmlNodeSetAttribute(elementNode, "posZ", toAttribute(round(dataValue[3], 5)))
			posSetX, posSetY, posSetZ = true, true, true
		elseif ( dataName == "rotation" ) then
			-- old race maps rotation isn't a table, so we need to convert it to a table
			if type(dataValue) ~= "table" then
				dataValue = { 0, 0, tonumber(dataValue) or 0 }
			end
			if dataValue[4] == "ZYX" then
				local skipConversion = getElementType(element) == "vehicle"
				if not skipConversion then
					local creatorResource = edf.edfGetCreatorResource(element)
					local children = creatorResource and definitionState.loaded[creatorResource] and definitionState.loaded[creatorResource].elements[getElementType(element)].children
					if children then
						for _, child in ipairs(children) do
							if child.type == "vehicle" then
								skipConversion = true
								break
							end
						end
					end
				end
				if not skipConversion then
					euler_ZYX_to_ZXY(dataValue)
				end
			end
			xmlNodeSetAttribute(elementNode, "rotX", toAttribute(round(dataValue[1], 3)))
			xmlNodeSetAttribute(elementNode, "rotY", toAttribute(round(dataValue[2], 3)))
			xmlNodeSetAttribute(elementNode, "rotZ", toAttribute(round(dataValue[3], 3)))
		elseif ( dataName == "scale" ) then
			if dataFields.scale then
				xmlNodeSetAttribute(elementNode, "scale", toAttribute(round(dataValue, 3)))
			end
		elseif ( dataName == "posX" or dataName == "posY" or dataName == "posZ") then
			xmlNodeSetAttribute(elementNode, dataName, toAttribute(round(dataValue, 5)))
			if (dataName == "posX") then
				posSetX = true
			elseif (dataName == "posY") then
				posSetY = true
			else
				posSetZ = true
			end
		elseif ( dataName == "rotX" or dataName == "rotY" or dataName == "rotZ") then
			xmlNodeSetAttribute(elementNode, dataName, toAttribute(round(dataValue, 3)))
		elseif ( dataName ~= "color1" and dataName ~= "color2" and dataName ~= "color3" and dataName ~= "color4" and ( not specialSyncers[dataName] or dataValue ~= getWorkingDimension() ) ) then
			local dataDefinition = dataFields[dataName]
			if not dataDefinition or dataDefinition.persistDefault == true or dataDefinition.default ~= dataValue then
				xmlNodeSetAttribute(elementNode, dataName, toAttribute(dataValue))
			end
		end
	end
	-- Ensure that the element has a position set, else the map file can't load
	-- This situation occurs when map is saved while someone is placing a new object.
	if (not posSetX or not posSetY or not posSetZ) then
		local x, y, z = getElementPosition(element)
		xmlNodeSetAttribute(elementNode, "posX", toAttribute(round(x, 5)))
		xmlNodeSetAttribute(elementNode, "posY", toAttribute(round(y, 5)))
		xmlNodeSetAttribute(elementNode, "posZ", toAttribute(round(z, 5)))
	end
	-- Save vehicle colors
	if ( getElementType(element) == "vehicle" ) then
		local vc = {getVehicleColor(element, true)}
		local colorString = vc[1]..","..vc[2]..","..vc[3]..","..vc[4]..","..vc[5]..","..vc[6]..","..vc[7]..","..vc[8]..","..vc[9]..","..vc[10]..","..vc[11]..","..vc[12]
		xmlNodeSetAttribute(elementNode, "color", toAttribute(colorString))
	end
	return elementNode
end

function failTest(reason)
	triggerClientEvent(root, "saveloadtest_return", resourceRoot, "test", false, false, reason)
	if mapState.testPhase then
		mapState.testPhase = "failed"
		stopTest()
	end
	return false
end

addEventHandler ( "testResource", root,
function (gamemodeName)
	if ( client and not isPlayerAllowedToDoEditorAction(client, "test") ) then
		triggerClientEvent(client, "saveloadtest_return", client, "test", false, false, "You don't have permissions to enable test mode!")
		triggerClientEvent(client, "resumeGUI", resourceRoot)
		return false
	end
	if mapState.testPhase then
		return false
	end
	if isEditorSaving() or isEditorOpeningResource() then
		triggerClientEvent(client, "saveloadtest_return", client, "test", false, false, "Cannot begin test while a save or load is in progress")
		triggerClientEvent(client, "resumeGUI", resourceRoot)
		return false
	end
	if not freeroamRes then
		triggerClientEvent(client, "saveloadtest_return", client, "test", false, false, "'freeroam' not found. Test could not be started.")
		triggerClientEvent(client, "resumeGUI", resourceRoot)
		return false
	end
	g_restoreEDF = nil
	stopTestRequested = false
	mapState.testPhase = "preparing"
	setElementData(resourceRoot, "g_in_test", true)
	triggerClientEvent(root, "suspendGUI", resourceRoot)
	saveResourceCoroutine = coroutine.create(saveResourceCoroutineFunction)
	resumeEditorCoroutine(saveResourceCoroutine, clearSaveResourceState, TEST_RESOURCE, true, nil, client, gamemodeName)
end )

function beginTest(client, gamemodeName)
	local testMap = getResourceFromName(TEST_RESOURCE)
	if not mapmanager.isMap(testMap) then
		return failTest("Dummy 'editor_test' resource may be corrupted!")
	end
	mapState.testPhase = "starting"
	g_default_spawnmaponstart = get"freeroam.spawnmaponstart"
	g_default_spawnmapondeath = get"freeroam.spawnmapondeath"
	g_default_welcometextonstart = get"freeroam.welcometextonstart"
	testSettingsSaved = true
	setupMapSettings()
	disablePickups(false)

	if gamemodeName == nil then
		gamemodeName = lastTestGamemodeName
	end
	lastTestGamemodeName = gamemodeName
	set("*freeroam.welcometextonstart", "false")
	set("*freeroam.spawnmaponstart", "false")
	if gamemodeName then
		set("*freeroam.spawnmapondeath", "false")
	end
	if getResourceState(freeroamRes) ~= "running" and not startResource(freeroamRes, true) then
		return failTest("Could not start freeroam. Check editor_main's resource ACL permissions.")
	end

	local function startTestResources()
		if stopTestRequested then
			mapState.testPhase = "cancelled"
			stopTest()
			return
		end
		if gamemodeName then
			testGamemode = getResourceFromName(gamemodeName)
			local success, started = pcall(mapmanager.changeGamemode, testGamemode, testMap)
			if not success or not started then
				return failTest("Could not start the test gamemode. Check its map compatibility and editor_main's resource ACL permissions.")
			end
			mapState.testPhase = "gamemode"
		else
			if getResourceState(testMap) ~= "running" and not startResource(testMap, true) then
				return failTest("Could not start the test map. Check editor_main's resource ACL permissions.")
			end
			mapState.testPhase = "map"
		end
		for i, player in ipairs(getElementsByType("player")) do
			setElementDimension(player, 0)
		end
	end

	local gamemode = gamemodeName and getResourceFromName(gamemodeName)
	if gamemode and getResourceState(gamemode) == "running" and definitionState.loaded[gamemode] then
		g_restoreEDF = gamemode
		if not stopResource(gamemode) then
			g_restoreEDF = nil
			return failTest("Could not stop the gamemode's EDF resource. Check editor_main's resource ACL permissions.")
		end
		-- Resource shutdown must finish before starting it as a gamemode.
		setTimer(startTestResources, 50, 1)
	else
		startTestResources()
	end
end

addEvent("stopTest", true)
function stopTest()
	if client and not isPlayerAllowedToDoEditorAction(client, "test") then
		editor_gui.outputMessage("You don't have permissions to enable test mode!", client, 255, 0, 0)
		triggerClientEvent(client, "suspendGUI", resourceRoot)
		return
	end
	if not mapState.testPhase or mapState.testPhase == "stopping" then return end
	if mapState.testPhase == "preparing" or mapState.testPhase == "starting" then
		stopTestRequested = true
		return
	end
	mapState.testPhase = "stopping"
	stopResource(freeroamRes)
	if testGamemode then
		if mapmanager.getRunningGamemode() == testGamemode then
			mapmanager.stopGamemode()
		elseif getResourceState(testGamemode) == "running" then
			stopResource(testGamemode)
		end
		testGamemode = nil
	end
	local testRes = getResourceFromName(TEST_RESOURCE)
	if testRes and getResourceState(testRes) == "running" then
		stopResource(testRes)
	end
	if testSettingsSaved then
		restoreSettings()
		testSettingsSaved = false
	end
	disablePickups(true)

	-- Keep the test locked until resource shutdown and EDF restoration have finished.
	setTimer(stopTest2, 50, 1)
end
addEventHandler("stopTest", root, stopTest)

function stopTest2()
	if g_restoreEDF then
		blockMapManager(g_restoreEDF)
		edf.edfStartResource(g_restoreEDF)
		g_restoreEDF = nil
	end
	setupMapSettings()
	for index, player in ipairs(getElementsByType("player")) do
		local x, y, z = getElementPosition(player)
		spawnPlayer(player, x, y, z, 0, 0, 0, getWorkingDimension())
	end
	-- Sync the in-memory settings, including changes which have not been saved.
	triggerClientEvent(root, "syncMapSettings", root, mapState.settings)
	mapState.testPhase = false
	stopTestRequested = false
	setElementData(resourceRoot, "g_in_test", nil)
	triggerClientEvent(root, "resumeGUI", root)
	triggerEvent("editor.fullTestEnded", root)
end

function restoreSettings()
	set("*freeroam.spawnmaponstart", g_default_spawnmaponstart)
	set("*freeroam.spawnmapondeath", g_default_spawnmapondeath)
	set("*freeroam.welcometextonstart", g_default_welcometextonstart)
end

addEvent("onPollStart")
addEventHandler("onPollStart", root, function()
	if mapState.testPhase then
		stopTest()
		cancelEvent()
	end
end)

-- dump settings
function dumpSave()
	if getBool("enableDumpSave", true) and not getElementData(resourceRoot, "g_in_test") and not isEditorOpeningResource() and not isEditorSaving() then
		quickSave(false,true)
	end
end

-- Only start autosave if its been at least 'dumpInterval' since previous save finished
function maybeDumpSave()
	if not lastTimeQuickSaveCompleted or getTickCount() - lastTimeQuickSaveCompleted >= dumpInterval * 0.9 then
		dumpSave()
	end
end

addEvent("dumpSaveSettings", true)
addEventHandler("dumpSaveSettings", root,
	function(enabled, interval)
		if tonumber(interval)*1000 ~= dumpInterval then
			if isTimer(dumpTimer) then
				killTimer(dumpTimer)
			end
			set("dumpSaveInterval", tostring(interval))
			dumpInterval = tonumber(interval)*1000
			dumpTimer = setTimer(maybeDumpSave, dumpInterval, 0)
		end
		if enabled ~= getBool("enableDumpSave", true) then
			set("enableDumpSave", tostring(enabled))
			if isTimer(dumpTimer) then
				killTimer(dumpTimer)
				dumpTimer = nil
			end
			if enabled then
				dumpTimer = setTimer(maybeDumpSave, dumpInterval, 0)
			end
		end
	end
)

addEventHandler("onPlayerLogin", root,
	function(prevaccount, account)
		local accountName = getAccountName(account)
		local adminGroups = split(get("admingroup") or "Admin",string.byte(','))
		for _,name in ipairs(adminGroups) do
			local group = aclGetGroup(name)
			if group then
				for i,obj in ipairs(aclGroupListObjects(group)) do
					if obj == 'user.' .. accountName or obj == 'user.*' then
						triggerClientEvent(source, "enableServerSettings", source, getBool("enableDumpSave", true), dumpInterval/1000)
					end
				end
			end
		end
	end
)

function getCurrentMapName()
	return mapState.name
end

function getBool(var,default)
	local result = get(var)
	if not result then
		return default
	end
	return result == 'true'
end

function round(num, idp)
	num = tonumber(num)
	if not num then
		return 0
	end
	local mult = 10^(idp or 0)
	return math.floor(num * mult + 0.5) / mult
end

function collectUsedObjectModels()
    local used = {}
    for _, obj in ipairs(getElementsByType("object", mapState.container)) do
        used[getElementModel(obj)] = true
    end
    return used
end

-- Write a per-map server script with a LOD_MAP only using used objects
function writeCustomScriptingExtension(resource, usedModels)
    local pairsOut = {}
    for model in pairs(usedModels) do
        local lod = EditorState.lodModels[model]
        if lod then
            table.insert(pairsOut, string.format("[%d] = %d", model, lod))
        end
    end
    table.sort(pairsOut)

    local header = [[
-- FILE: mapEditorScriptingExtension_s.lua
-- PURPOSE: Prevent the map editor feature set being limited by what MTA can load from a map file by adding a script file to maps
-- VERSION: RemoveWorldObjects (v1) AutoLOD (v4) MarkerTarget (v1) DeleteElementData (v1)

local usedLODModels = {}
local LOD_MAP = {}
local removedModels

local function clearMapElementData(parent)
	for _, element in ipairs(getElementChildren(parent)) do
		for key in pairs(getAllElementData(element)) do
			removeElementData(element, key)
		end
		clearMapElementData(element)
	end
end

function onResourceStartOrStop(startedResource)
	local startEvent = eventName == "onResourceStart"
	if startEvent and get(getResourceName(startedResource)..".removeMapElementData") == true then
		removedModels = {}
	elseif not startEvent and removedModels then
		for _, model in ipairs(removedModels) do
			restoreWorldModel(unpack(model))
		end
		return
	end

	local removeObjects = getElementsByType("removeWorldObject", source)

	for removeID = 1, #removeObjects do
		local objectElement = removeObjects[removeID]
		local objectModel = getElementData(objectElement, "model")
		local objectLODModel = getElementData(objectElement, "lodModel")
		local posX = getElementData(objectElement, "posX")
		local posY = getElementData(objectElement, "posY")
		local posZ = getElementData(objectElement, "posZ")
		local objectInterior = getElementData(objectElement, "interior") or 0
		local objectRadius = getElementData(objectElement, "radius")

		if startEvent then
			-- Keep the restore arguments after clearing the map data.
			if removedModels then
				table.insert(removedModels, {objectModel, objectRadius, posX, posY, posZ, objectInterior})
				table.insert(removedModels, {objectLODModel, objectRadius, posX, posY, posZ, objectInterior})
			end
			removeWorldModel(objectModel, objectRadius, posX, posY, posZ, objectInterior)
			removeWorldModel(objectLODModel, objectRadius, posX, posY, posZ, objectInterior)
		else
			restoreWorldModel(objectModel, objectRadius, posX, posY, posZ, objectInterior)
			restoreWorldModel(objectLODModel, objectRadius, posX, posY, posZ, objectInterior)
		end
	end

	if startEvent then
		for i, marker in ipairs(getElementsByType("marker", source)) do
			local target = getElementData(marker, "target")
			if target then
				local markerType = getMarkerType(marker)
				if markerType == "ring" or markerType == "checkpoint" then
					if type(target) == "string" then
						target = split(target, 44)
					end
					if type(target) == "table" then
						local x, y, z = tonumber(target[1]), tonumber(target[2]), tonumber(target[3])
						if x and y and z then
							setMarkerTarget(marker, x, y, z)
						end
					end
				end
			end
		end

		local resourceName = getResourceName(startedResource)
		local useLODs = get(resourceName..".useLODs")
		local objectsTable = getElementsByType("object", source)
		if useLODs then

			for objectID = 1, #objectsTable do
				local objectElement = objectsTable[objectID]
				local objectModel = getElementModel(objectElement)
				local lodModel = LOD_MAP[objectModel]

				if lodModel then
					local objectX, objectY, objectZ = getElementPosition(objectElement)
					local objectRX, objectRY, objectRZ = getElementRotation(objectElement)
					local objectInterior = getElementInterior(objectElement)
					local objectDimension = getElementDimension(objectElement)
					local lodObject = createObject(lodModel, objectX, objectY, objectZ, objectRX, objectRY, objectRZ, true)

					setElementInterior(lodObject, objectInterior)
					setElementDimension(lodObject, objectDimension)

					setElementParent(lodObject, objectElement)
					setLowLODElement(objectElement, lodObject)

					usedLODModels[lodModel] = true
				end
			end
		end

		for i = 1, #objectsTable do
			local objectElement = objectsTable[i]
			local x, y, z = getElementPosition(objectElement)
			local offsetX = tonumber(getElementData(objectElement, "moveX"))
			local offsetY = tonumber(getElementData(objectElement, "moveY"))
			local offsetZ = tonumber(getElementData(objectElement, "moveZ"))
			if (offsetX and math.abs(offsetX) > 0) or (offsetY and math.abs(offsetY) > 0) or (offsetZ and math.abs(offsetZ) > 0) then
				if not offsetX then offsetX = 0 end
				if not offsetY then offsetY = 0 end
				if not offsetZ then offsetZ = 0 end

				local speed = tonumber(getElementData(objectElement, "moveSpeed")) or 1
				local delay = tonumber(getElementData(objectElement, "moveDelay")) or 0
				local time = getDistanceBetweenPoints3D(x,y,z,x + offsetX,y + offsetY,z + offsetZ) / speed * 1000

				local currentPosX, currentPosY, currentPosZ = getElementPosition(objectElement)
				local endPosX = currentPosX + offsetX
				local endPosY = currentPosY + offsetY
				local endPosZ = currentPosZ + offsetZ
				local properties = {
					moveTime = time,
					delay = delay,
					initialPosX = currentPosX,
					initialPosY = currentPosY,
					initialPosZ = currentPosZ,
					endPosX = endPosX,
					endPosY = endPosY,
					endPosZ = endPosZ,
				}
				if delay > 0 then
					setTimer(onObjectReachedInitialPosition, delay, 1, objectElement, properties)
				else
					onObjectReachedInitialPosition(objectElement, properties)
				end
			end
		end

		if removedModels then
			local dynamicRoot = getResourceDynamicElementRoot(startedResource)
			for _, map in ipairs(getElementChildren(resourceRoot, "map")) do
				if map ~= dynamicRoot then
					clearMapElementData(map)
				end
			end
		end
	end
end
addEventHandler("onResourceStart", resourceRoot, onResourceStartOrStop)
addEventHandler("onResourceStop", resourceRoot, onResourceStartOrStop)

function onObjectReachedEndPosition(objectElement, properties)
	if not isElement(objectElement) then return end
	stopObject(objectElement)
	local time = properties.moveTime
	local delay = properties.delay
	local initialPosX = properties.initialPosX
	local initialPosY = properties.initialPosY
	local initialPosZ = properties.initialPosZ
	moveObject(objectElement, time, initialPosX, initialPosY, initialPosZ)
	setTimer(onObjectReachedInitialPosition, time + delay, 1, objectElement, properties)
end

function onObjectReachedInitialPosition(objectElement, properties)
	if not isElement(objectElement) then return end
	stopObject(objectElement)
	local time = properties.moveTime
	if not time then return end
	local delay = properties.delay
	local endPosX = properties.endPosX
	local endPosY = properties.endPosY
	local endPosZ = properties.endPosZ
	moveObject(objectElement, time, endPosX, endPosY, endPosZ)
	setTimer(onObjectReachedEndPosition, time + delay, 1, objectElement, properties)
end

local function onPlayerResourceStart(resourceElement)
	local mapResource = resourceElement == resource

	if not mapResource then
		return
	end

	triggerClientEvent(source, "setLODsClient", resourceRoot, usedLODModels)
end
addEventHandler("onPlayerResourceStart", root, onPlayerResourceStart)

-- MTA LOD Table [object] = [lodmodel] trimmed to only include objects used in map

LOD_MAP = {
]]

    local footer = "\n}\n"

    local body
    if #pairsOut > 0 then
        body = "    " .. table.concat(pairsOut, ", ") .. "\n"
    else
        -- No LOD-able models used – keep table empty but valid
        body = ""
    end

    local out = header .. body .. footer

    local outPath = ":" .. getResourceName(resource) .. "/mapEditorScriptingExtension_s.lua"
    if fileExists(outPath) then
		fileDelete(outPath)
	end
    local fh = fileCreate(outPath)
    if not fh then
		return false
	end
    fileWrite(fh, out)
    fileClose(fh)
    return true
end
