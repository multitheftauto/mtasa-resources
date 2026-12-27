local definitionState = EditorState.definitions

local clientGUILoaded = {} --We don't want to trigger client events if they haven't downloaded client scripts yet

addEventHandler("onPlayerQuit", root,
	function()
		clientGUILoaded[source] = nil
	end
)

addEventHandler ( "onResourceStart", resourceRoot,
	function(resource)
		if getResourceState( edf.res ) == "running" then
			local definitionsList = edf.edfGetLoadedEDFResources()
			for index, resource2 in ipairs(definitionsList) do
				registerEDF( resource2 )
			end
		end

		if resource == getThisResource() then
			if not hasObjectPermissionTo(getThisResource(), "general.ModifyOtherObjects") then
				outputChatBox("** WARNING: Resource editor_main hasn't access to the ModifyOtherObjects ACL right. ",
				              root, 255, 50, 50)
				outputChatBox("** You won't be able to work with maps or EDFs unless you change it!",
				              root, 255, 50, 50)
				outputDebugString("** Resource editor_main hasn't access to the ModifyOtherObjects ACL right. ",
				                  2, 255, 50, 50)
				outputDebugString("** You won't be able to work with maps or EDFs unless you change it!",
				                  2, 255, 50, 50)
			end
		end
	end
)

local function getPlayersWithGUI()
	local players = {}
	for _, player in ipairs(getElementsByType("player")) do
		if clientGUILoaded[player] then
			players[#players + 1] = player
		end
	end
	return players
end

function registerEDF( resource )
	--ignore edf
	if resource == edf.res then
		return
	end
	definitionState.loaded[resource] = edf.edfGetDefinition(resource)
	local players = getPlayersWithGUI()
	if #players > 0 then
		triggerClientEvent ( players, "doLoadEDF", root, definitionState.loaded[resource], getResourceName ( resource ), isEditorOpeningResource() )
	end
end
addEventHandler ( "onEDFLoad", root, registerEDF)

addEventHandler ( "onEDFUnload", root,
	function ( resource )
		if not definitionState.loaded[resource] then return end -- Only unload if the EDF has been loaded
		definitionState.loaded[resource] = nil
		local players = getPlayersWithGUI()
		if #players > 0 then
			triggerClientEvent ( players, "doUnloadEDF", root, getResourceName ( resource ), isEditorOpeningResource() )
		end
	end
)

local function sendEDF()
	clientGUILoaded[source] = true
	for resource, resourceDefinition in pairs(definitionState.loaded) do
		local isMapLoading = isEditorOpeningResource()
		triggerClientEvent ( source, "doLoadEDF", root, resourceDefinition, getResourceName ( resource ), isMapLoading )
	end
end
addEventHandler ( "onClientGUILoaded", root, sendEDF)
addEventHandler ( "onPlayerResourceStart", root, function ( startedResource )
	if startedResource == resource then
		sendEDF()
	end
end )
