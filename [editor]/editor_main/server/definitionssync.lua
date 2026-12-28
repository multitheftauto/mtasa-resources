local definitionState = EditorState.definitions

addEventHandler("onClientGUILoaded", root, function()
	triggerClientEvent(source, "syncEDFDefinitions", source, definitionState.catalog)
end)

local function loadedResources()
	local loaded = {}
	for _, resource in pairs(edf.edfGetLoadedEDFResources()) do
		loaded[resource] = true
	end
	return loaded
end

addEventHandler("onResourceStart", resourceRoot, function()
	if getResourceState(edf.res) ~= "running" then return end
	local loaded = loadedResources()
	local catalog = definitionState.catalog
	catalog.availEDF, catalog.addedEDF = {}, {}
	for _, resource in ipairs(getResources()) do
		if resource ~= edf.res and resource ~= getThisResource() and edf.edfHasDefinition(resource) then
			local list = loaded[resource] and catalog.addedEDF or catalog.availEDF
			table.insert(list, getResourceName(resource))
		end
	end
end)

function definitionState.select(names)
	local catalog = definitionState.catalog
	local selected = {}
	for _, name in ipairs(names) do selected[name] = true end
	local available = {}
	for _, list in ipairs({catalog.availEDF, catalog.addedEDF}) do
		for _, name in ipairs(list) do
			if not selected[name] then table.insert(available, name) end
		end
	end
	catalog.addedEDF, catalog.availEDF = names, available
	return catalog
end

local function updateResources(names, loaded, enable)
	local valid = {}
	for _, name in ipairs(names) do
		local resource = getResourceFromName(name)
		if resource or name == "editor_main" then table.insert(valid, name) end
		if resource and (enable or name ~= "editor_main") and enable ~= (loaded[resource] == true) then
			local message = (enable and "loading " or "unloading ") .. name .. " def."
			outputServerLog(message)
			outputConsole(message)
			if enable then
				blockMapManager(resource)
				edf.edfStartResource(resource)
			else
				edf.edfStopResource(resource)
			end
			loaded[resource] = enable
		end
	end
	return valid
end

-- Keep the current definitions alive until the replacement map is ready.
function definitionState.prepare(names)
	if client and not isPlayerAllowedToDoEditorAction(client, "definitions") then
		-- Loading with already active definitions does not require changing them.
		local loaded = loadedResources()
		for _, name in ipairs(names) do
			if not loaded[getResourceFromName(name)] then return false end
		end
		return true, false
	end
	updateResources(names, loadedResources(), true)
	for _, name in ipairs(names) do
		if not definitionState.loaded[getResourceFromName(name)] then return false, true end
	end
	return true, true
end

function definitionState.reset()
	local catalog = definitionState.catalog
	catalog.addedEDF = updateResources(catalog.addedEDF, loadedResources(), false)
	triggerClientEvent("syncEDFDefinitions", root, definitionState.select({"editor_main"}))
end

function reloadEDFDefinitions(newEDF,noOutput)
	if client and not isPlayerAllowedToDoEditorAction(client,"definitions") then
		editor_gui.outputMessage ("You don't have permissions to change the map definitions!", client,255,0,0)
		triggerClientEvent(client, 'syncEDFDefinitions', root, definitionState.catalog)
		return
	end

	if client and not noOutput then
		editor_gui.outputMessage ( getPlayerName(client).." updated the loaded definitions.", root, 255, 255, 0 )
	end
	local loaded = loadedResources()
	newEDF.addedEDF = updateResources(newEDF.addedEDF, loaded, true)
	newEDF.availEDF = updateResources(newEDF.availEDF, loaded, false)
	definitionState.catalog = newEDF
	triggerClientEvent('syncEDFDefinitions', root, definitionState.catalog)
end
addEvent ( "reloadEDFDefinitions", true )
addEventHandler ( "reloadEDFDefinitions", root, reloadEDFDefinitions )

addEventHandler ( "onResourceStop",resourceRoot,
	function()
		if not definitionState.catalog then return end --allEDF is cleared when the editor is stopped (prevent a debug error)
		for i, resourceName in ipairs(definitionState.catalog.addedEDF) do
			local resource = getResourceFromName(resourceName)
			if resource and getResourceState ( resource ) == "running" then
				stopResource ( resource )
			end
		end
	end
)

local gamemodeToCancel
addEventHandler ( "onGamemodeStart", root,
	function ( resource )
		if resource == gamemodeToCancel then
			cancelEvent(true)
			gamemodeToCancel = nil
		end
	end
)

function blockMapManager ( resource )
	if mapmanager.isGamemode(resource) then
		gamemodeToCancel = resource
	else
		gamemodeToCancel = nil
	end
end
