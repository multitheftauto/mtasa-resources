local mapState = EditorState.map

-- Public editor events and shared entry points for map operations.
MapIO = {
	dumpResource = "editor_dump",
	testResource = "editor_test",
}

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
		setTimer(MapIO.startAutosave, 1000, 1)
	end
)

function getCurrentMapName()
	return mapState.name
end

-- Resume the same job after each yield. Never look up a newer operation from a timer.
function MapIO.run(work, delay, finished, ...)
	local thread = coroutine.create(work)
	local function step(...)
		local ok, result = coroutine.resume(thread, ...)
		if not ok then outputDebugString(tostring(result), 1) end
		if ok and coroutine.status(thread) == "suspended" then
			setTimer(step, delay, 1)
		else
			finished(ok, result)
		end
	end
	step(...)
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
				mapState.name = MapIO.dumpResource
			end
		end
		resetEditorHistory()
		for index, child in ipairs(getElementChildren(mapState.container)) do
			destroyElement(child)
		end
		restoreAllWorldModels ( )
		passDefaultMapSettings()
		triggerClientEvent ( client, "saveloadtest_return", client, "new", true )
		triggerEvent("onNewMap", resourceRoot)
		dumpSave()
		editor_gui.outputMessage(stripHexCode(getPlayerName(client)).." started a new map.", root, 255, 0, 0)

		mapState.lastTestGamemodeName = nil
	end
)
