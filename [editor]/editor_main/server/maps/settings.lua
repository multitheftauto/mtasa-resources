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
	rainlevel = false,
	cloudsenabled = true,
	sunsize = false,
	moonsize = false,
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
			if mapState.settings.gravity ~= value then return end
			for i, p in ipairs(getElementsByType("player")) do
				setPedGravity(p, value)
			end
		end, 1000, 1)
	end,

	gamespeed = setGameSpeed,

	waveheight = setWaveHeight,

	cloudsenabled = setCloudsEnabled,

	rainlevel = function(value)
		if value then setRainLevel(value) else resetRainLevel() end
	end,

	sunsize = function(value)
		if value then setSunSize(value) else resetSunSize() end
	end,

	moonsize = function(value)
		if value then setMoonSize(value) else resetMoonSize() end
	end,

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

	local rain = tonumber(newMapSettings.rainlevel)
	newMapSettings.rainlevel = rain and rain >= 0 and rain <= 10 and rain or false
	newMapSettings.cloudsenabled = newMapSettings.cloudsenabled ~= false and tonumber(newMapSettings.cloudsenabled) ~= 0
	local sun, moon = tonumber(newMapSettings.sunsize), tonumber(newMapSettings.moonsize)
	newMapSettings.sunsize = sun and sun >= 0 and sun < math.huge and sun or false
	newMapSettings.moonsize = moon and moon >= 0 and moon <= 255 and moon % 1 == 0 and moon or false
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
				for index, name in ipairs(definitionState.catalog.availEDF) do
					if name == gamemodeResName then
						table.remove(definitionState.catalog.availEDF, index)
						break
					end
				end
				edfLoaded = true
			end
		end
		if edfLoaded then
			triggerClientEvent('syncEDFDefinitions', root, definitionState.catalog)
		end
	end
end
addEventHandler("doSaveMapSettings", root, function(settings)
	if not client or type(settings) ~= "table" or type(settings.addedGamemodes) ~= "table" then return end
	doSaveNewMapSettings(settings, false)
end)

local function listGamemodes(resource)
	local selected, available, added = {}, {}, {}
	if resource then
		for _, name in ipairs(split(getResourceInfo(resource, "gamemodes") or "", ",")) do
			selected[name] = true
		end
	end
	for _, mode in ipairs(mapmanager.getGamemodes()) do
		local name = getResourceName(mode)
		if selected[name] then
			table.insert(added, name)
		elseif resource or name:lower() ~= "freeroam" then
			table.insert(available, name)
		end
	end
	return available, added
end

function setupMapSettings()
	resetMapInfo()
	if getResourceState( mapmanager.res ) ~= "running" then
		return
	end
	if not mapState.settings.availGamemodes then mapState.settings.availGamemodes = listGamemodes() end
	doSaveNewMapSettings(mapState.settings, true)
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
	mapState.settings.availGamemodes, mapState.settings.addedGamemodes = listGamemodes()
	doSaveNewMapSettings(mapState.settings, true)

	definitionState.reset()
	triggerClientEvent(root, "syncMapSettings", root, mapState.settings, true)
end

function mapState.readSettings(mapResource)
	local current = {gamemodeSettings = {}}
	--General settings
	local settings = getSettings(mapResource)
	if not settings then return false end
	for settingName,settingValue in pairs(defaults) do
		if settings[settingName] then
			current[settingName] = fromJSON(settings[settingName])
			if current[settingName] == nil then
				current[settingName] = settings[settingName]
			end
		else
			current[settingName] = defaults[settingName]
		end
	end
	if settings.time then
		current.timeHour = gettok ( settings.time, 1, 58 )
		current.timeMinute = gettok ( settings.time, 2, 58 )
	end
	--Gamemode settings
	for settingName,settingValue in pairs(settings) do
		local decoded = fromJSON(settingValue)
		if decoded ~= nil then settings[settingName] = decoded end
	end
	current.minplayers =	settings.minplayers or current.minplayers
	current.maxplayers =	settings.maxplayers or current.maxplayers
	current.availGamemodes, current.addedGamemodes = listGamemodes(mapResource)
	current.metaName = getResourceInfo(mapResource,"name") or ""
	current.metaAuthor = getResourceInfo(mapResource,"author") or ""
	current.metaVersion = getResourceInfo(mapResource,"version") or "1.0"
	current.metaDescription = getResourceInfo(mapResource,"description") or ""
	--
	current.newSettings = settings
	return current
end

function getSettings(resource)
	local meta = xmlLoadFile( ':' .. getResourceName(resource) .. '/' .. "meta.xml" )
	if not meta then return false end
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
