local definitionState = EditorState.definitions

addEventHandler ( "onClientGUILoaded", root,
	function()
		triggerClientEvent ( source, "syncEDFDefinitions", source, definitionState.catalog )
	end
)

function setClientAddedEDFs(resources)
	table.map(resources, getResourceName)
	-- move superfluous resources to available list
	for i=#definitionState.catalog.addedEDF,1,-1 do
		if not table.find(resources, definitionState.catalog.addedEDF[i]) then
			table.insert(definitionState.catalog.availEDF, definitionState.catalog.addedEDF[i])
			table.remove(definitionState.catalog.addedEDF, i)
		end
	end
	-- remove added resources from available list
	table.subtract(definitionState.catalog.availEDF, resources)
	-- set added list
	definitionState.catalog.addedEDF = resources
	triggerClientEvent('syncEDFDefinitions', root, definitionState.catalog)
end

function addClientEDFs(edfsToAdd)
	for i,edfToAdd in ipairs(edfsToAdd) do
		edfToAdd = getResourceName(edfToAdd)
		for j,availResName in ipairs(definitionState.catalog.availEDF) do
			if availResName == edfToAdd then
				table.remove(definitionState.catalog.availEDF, j)
				table.insert(definitionState.catalog.addedEDF, edfToAdd)
				break
			end
		end
	end
	triggerClientEvent('syncEDFDefinitions', root, definitionState.catalog)
end

function removeClientEDFs(edfsToRemove)
	for i,edfToRemove in ipairs(edfsToRemove) do
		edfToRemove = getResourceName(edfToRemove)
		for j,addedResName in ipairs(definitionState.catalog.addedEDF) do
			if addedResName == edfToRemove then
				table.remove(definitionState.catalog.addedEDF, j)
				table.insert(definitionState.catalog.availEDF, edfToRemove)
				break
			end
		end
	end
	triggerClientEvent('syncEDFDefinitions', root, definitionState.catalog)
end

function getClientAvailableEDFs()
	return table.map(table.shallowcopy(definitionState.catalog.availEDF), getResourceFromName)
end

function getClientAddedEDFs()
	return table.map(table.shallowcopy(definitionState.catalog.addedEDF), getResourceFromName)
end

addEventHandler ( "onResourceStart", resourceRoot,
	function ()
		if getResourceState( edf.res ) == "running" then
			local loadedDefs = edf.edfGetLoadedEDFResources()
			--get EDF defs
			local resources = getResources()
			definitionState.catalog.availEDF = {}
			definitionState.catalog.addedEDF = {}
			for k,v in ipairs(resources) do
				if v ~= edf.res and v ~= getThisResource() and edf.edfHasDefinition(v) then
					local loaded = false
					for k2, loadedResource in pairs(loadedDefs) do
						if v == loadedResource then
							loaded = true
							break
						end
					end
					if ( loaded ) then
						table.insert ( definitionState.catalog.addedEDF, getResourceName ( v ) )
					else
						table.insert ( definitionState.catalog.availEDF, getResourceName ( v ) )
					end
				end
			end
		end
	end
)

function reloadEDFDefinitions(newEDF,noOutput)
	if client and not isPlayerAllowedToDoEditorAction(client,"definitions") then
		editor_gui.outputMessage ("You don't have permissions to change the map definitions!", client,255,0,0)
		triggerClientEvent(client, 'syncEDFDefinitions', root, definitionState.catalog)
		return
	end

	if client and not noOutput then
		editor_gui.outputMessage ( getPlayerName(client).." updated the loaded definitions.", root, 255, 255, 0 )
	end
	local loadedDefs = edf.edfGetLoadedEDFResources()
	--load new defs
	for k,resourceName in ipairs(newEDF.addedEDF) do
		--check if the resource is loaded already
		local resource = getResourceFromName ( resourceName )
		if resource then
			local loaded = false
			for k2, loadedResource in ipairs(loadedDefs) do
				if loadedResource == resource then
					loaded = true
					break
				end
			end
			if loaded == false then
				outputServerLog ( "loading "..resourceName.." def." )
				outputConsole ( "loading "..resourceName.." def." )
				--Only accept server config files and general files (for edf icons)
				-- startResource ( getResourceFromName(resourceName),false,true,false,false,false,false,false,true)
				blockMapManager ( resource ) --Stop mapmanager from treating this like a game.  LIFE IS NOT A GAME.
				edf.edfStartResource ( resource )
			end
		else
			if resourceName ~= "editor_main" then
				table.remove(newEDF.addedEDF, k)
			end
		end
	end
	--unload defs
	for k, resourceName in ipairs(newEDF.availEDF) do
		if resourceName ~= "editor_main" then
			local resource = getResourceFromName ( resourceName )
			if resource then
				local loaded = false
				for k2, loadedResource in ipairs(loadedDefs) do
					if loadedResource == resource then
						loaded = true
						break
					end
				end
				if loaded == true then
					outputServerLog ( "unloading "..resourceName.." def." )
					outputConsole ( "unloading "..resourceName.." def." )
					-- stopResource ( getResourceFromName(resourceName) )
					edf.edfStopResource ( resource )
				end
			else
				table.remove(newEDF.availEDF, k)
			end
		end
	end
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
