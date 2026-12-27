local definitionState = EditorState.definitions
local mapState = EditorState.map

--current settings' table, initially default map settings
local defaults = {
	gamespeed = 1,
	gravity = "0.008",
	locked_time = false,
	useLODs = false,
	removeMapElementData = false,
	timeHour = 12,
	timeMinute = 00,
	waveheight = 0,
	weather = 0,
	metaAuthor = "",
	metaDescription = "",
	metaName = "",
	metaVersion = "1.0.0",
	minplayers = 0,
	maxplayers = 128,
}

-- Settings are scalars. Never let a live map overwrite the defaults.
function makeSettingsDefault()
	local settings = {}
	for name, value in pairs(defaults) do
		settings[name] = value
	end
	return settings
end

mapState.defaults = defaults
mapState.settings = makeSettingsDefault()
mapState.settings.gamemodeSettings = {}
mapState.settings.addedGamemodes = {}

local mapSettingAction = {
	timeHour = function ( value )
		setTime(value, mapState.settings.timeMinute)
	end,

	timeMinute = function ( value )
		setTime(mapState.settings.timeHour, value)
	end,

	weather = function ( value )
		setWeather(value)
	end,

	gravity = function(value)
		setGravity(value)
		setTimer(function()
			for i, p in ipairs(getElementsByType("player")) do
				setPedGravity(p, value)
			end
		end, 1000, 1)
	end,

	gamespeed = setGameSpeed,

	waveheight = setWaveHeight,

	locked_time = function(value)
		if (value) then
			setMinuteDuration(100000)
		else
			setMinuteDuration(1000)
		end
	end
}


function doSaveNewMapSettings( newMapSettings, hidden )
	if client and not hidden and not isPlayerAllowedToDoEditorAction(client,"mapSettings") then
		editor_gui.outputMessage ("You don't have permissions to change the map settings!", client,255,0,0)
		triggerClientEvent ( client, "syncMapSettings", root, mapState.settings )
		return
	end

	mapState.settings = newMapSettings
	for setting, value in pairs(mapState.settings) do
		if mapSettingAction[setting] then
			mapSettingAction[setting](value)
		end
	end
	if not hidden then
		editor_gui.outputMessage ( getPlayerName(client).." updated the map settings.", root, 255, 255, 0 )
		local recipients = {}
		for k,v in ipairs(getElementsByType("player")) do
			if v ~= client then
				recipients[#recipients + 1] = v
			end
		end
		if #recipients > 0 then
			triggerClientEvent ( recipients, "syncMapSettings", root, mapState.settings )
		end
		--start definitions from added gamemodes if necessary
		local edfLoaded
		for _, gamemodeResName in ipairs(mapState.settings.addedGamemodes) do
			local gamemode = getResourceFromName(gamemodeResName)
			if gamemode and edf.edfHasDefinition(gamemode) and getResourceState(gamemode) ~= 'running' then
				blockMapManager(gamemode) --Stop mapmanager from treating this like a game.  LIFE IS NOT A GAME.
				edf.edfStartResource(gamemode)
				table.insert(definitionState.catalog.addedEDF, gamemodeResName)
				local index = table.find(definitionState.catalog.availEDF, gamemodeResName)
				if index then
					table.remove(definitionState.catalog.availEDF, index)
				end
				edfLoaded = true
			end
		end
		if edfLoaded then
			triggerClientEvent('syncEDFDefinitions', root, definitionState.catalog)
		end
	end
end
addEventHandler ( "doSaveMapSettings", root, doSaveNewMapSettings )

function setupMapSettings()
	resetMapInfo()
	if getResourceState( mapmanager.res ) ~= "running" then
		return
	end
	--get the gamemodes
	local gamemodes = mapmanager.getGamemodes()
	mapState.settings.availGamemodes = {}

	for k,v in ipairs(gamemodes) do
		local name = getResourceName ( v )
		if string.lower(name) ~= "freeroam" then
			table.insert ( mapState.settings.availGamemodes, name )
		end
	end
	for setting, value in pairs(mapState.settings) do
		if mapSettingAction[setting] then
			mapSettingAction[setting](value)
		end
	end
end
addEventHandler ( "onResourceStart", resourceRoot, setupMapSettings )

addEventHandler ( "onClientGUILoaded", root,
	function()
		triggerClientEvent ( source, "syncMapSettings", source, mapState.settings )
	end
)

function passDefaultMapSettings()
	mapState.settings = makeSettingsDefault()
	mapState.settings.gamemodeSettings = {}
	mapState.settings.availGamemodes = {}
	mapState.settings.addedGamemodes = {}
	local gamemodes = mapmanager.getGamemodes()
	for k,v in ipairs(gamemodes) do
		local name = getResourceName ( v )
		if string.lower(name) ~= "freeroam" then
			table.insert ( mapState.settings.availGamemodes, name )
		end
	end
	doSaveNewMapSettings(mapState.settings, true)

	-- Unload definitions
	local loadedDefs = edf.edfGetLoadedEDFResources()
	for k, resourceName in ipairs(definitionState.catalog.addedEDF) do
		if ( resourceName ~= "editor_main" ) then
			local resource = getResourceFromName(resourceName)
			if ( resource ) then
				local loaded = false
				for k2, loadedResource in ipairs(loadedDefs) do
					if ( loadedResource == resource ) then
						loaded = true
						break
					end
				end
				if ( loaded == true ) then
					outputServerLog("Unloading "..resourceName.." def.")
					outputConsole("Unloading "..resourceName.." def.")
					edf.edfStopResource(resource)
				end
			else
				table.remove(definitionState.catalog.availEDF, k)
			end
		end
	end

	setClientAddedEDFs({getResourceFromName("editor_main")})
	triggerClientEvent(root, "syncMapSettings", root, mapState.settings)
end

function passNewMapSettings()

	if mapState.name == false then return end

	local mapResource = getResourceFromName(mapState.name)

	--General settings
	local settings = getSettings(mapResource)
	for settingName,settingValue in pairs(defaults) do
		if settings[settingName] then
			mapState.settings[settingName] = fromJSON(settings[settingName])
			if mapState.settings[settingName] == nil then
				mapState.settings[settingName] = settings[settingName]
			end
		else
			mapState.settings[settingName] = defaults[settingName]
		end
	end
	if settings.time then
		mapState.settings.timeHour = gettok ( settings.time, 1, 58 )
		mapState.settings.timeMinute = gettok ( settings.time, 2, 58 )
	end
	--Gamemode settings
	for settingName,settingValue in pairs(settings) do
		settings[settingName] = fromJSON(settingValue)
	end
	mapState.settings.minplayers =	settings.minplayers or mapState.settings.minplayers
	mapState.settings.maxplayers =	settings.maxplayers or mapState.settings.maxplayers
	--Resource info
	local gamemodesString = getResourceInfo(mapResource,"gamemodes") or ""
	--compile the added gamemodes into an array
	local gamemodesArray = {}
	for k,gamemodeName in ipairs(split(gamemodesString,string.byte(','))) do
		gamemodesArray[gamemodeName] = true
	end

	mapState.settings.availGamemodes = {}
	mapState.settings.addedGamemodes = {}
	local gamemodes = mapmanager.getGamemodes()
	for k,gamemodeRes in ipairs(gamemodes) do
		local gamemodeName = getResourceName ( gamemodeRes )
		if ( gamemodesArray[gamemodeName] ) then
			table.insert ( mapState.settings.addedGamemodes, gamemodeName )
		else
			table.insert ( mapState.settings.availGamemodes, gamemodeName )
		end
	end
	mapState.settings.metaName = getResourceInfo(mapResource,"name") or ""
	mapState.settings.metaAuthor = getResourceInfo(mapResource,"author") or ""
	mapState.settings.metaVersion = getResourceInfo(mapResource,"version") or "1.0"
	mapState.settings.metaDescription = getResourceInfo(mapResource,"description") or ""
	--
	mapState.settings.newSettings = settings
	-- sync it
	triggerClientEvent ( root, "syncMapSettings", root, mapState.settings )
end

function getSettings(resource)
	local meta = xmlLoadFile( ':' .. getResourceName(resource) .. '/' .. "meta.xml" )
	local settings = {}
	local settingsNode = xmlFindChild ( meta, "settings" ,0 )
	if not settingsNode then xmlUnloadFile ( meta ) return settings end
	local nodes = xmlNodeGetChildren ( settingsNode )
	for i,node in ipairs(nodes) do
		if xmlNodeGetName(node) == "setting" then
			local name = xmlNodeGetAttribute(node,"name")
			local value = xmlNodeGetAttribute(node,"value")
			if ( name ) and ( value ) then
				if string.find(name,"*") == 1 or string.find(name,"#") == 1 or string.find(name,"@") == 1 then
					name = string.sub(name,2)
				end
				settings[name] = value
			end
		end
	end
	xmlUnloadFile ( meta )
	return settings
end
