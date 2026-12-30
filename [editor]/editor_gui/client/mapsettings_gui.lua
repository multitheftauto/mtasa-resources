local mapState = GUIState.map
local mapsettings = mapState.controls
local screenX, screenY = GUIState.screenX, GUIState.screenY

local weather = {
[1] = "Hot, Sunny, Clear [0]",
[2] = "Sunny, Low Clouds [1]",
[3] = "Sunny, Clear [2]",
[4] = "Sunny, Cloudy [3]",
[5] = "Dark Clouds [4]",
[6] = "Sunny, More Low Clouds [5]",
[7] = "Sunny, Even More Low Clouds [6]",
[8] = "Cloudy Skies [7]",
[9] = "Thunderstorm [8]",
[10] = "Foggy [9]",
[11] = "Sunny, Cloudy (2) [10]",
[12] = "Hot, Sunny, Clear (2) [11]",
[13] = "White, Cloudy [12]",
[14] = "Sunny, Clear (2) [13]",
[15] = "Sunny, Low Clouds (2) [14]",
[16] = "Dark Clouds (2) [15]",
[17] = "Thunderstorm (2) [16]",
[18] = "Hot, Cloudy [17]",
[19] = "Hot, Cloudy (2) [18]",
[20] = "Sandstorm [19]"
}

local function closeMapSettings()
	mapsettings.hideDescription()
	guiSetVisible(mapsettings.window, false)
	setGUIShowing(true)
	guiSetInputEnabled(false)
	setWorldClickEnabled(true)
	GUIState.tutorial.advance("mapClosed")
	setCameraMatrix(unpack(mapState.camera))
end

function showMapSettings()
	mapState.camera = {getCameraMatrix()}
	refreshGamemodeSettings()
	setMapSettings()
	setGUIShowing(false)
	guiSetInputEnabled(true)
	setWorldClickEnabled(false)
	guiSetVisible(mapsettings.window, true)
end

local function cancelMapSettings()
	resetGamemodeEditor()
	setMapSettings()
	local settings = mapState.settings
	setTime(settings.timeHour, settings.timeMinute)
	setWaveHeight(settings.waveheight)
	if settings.rainlevel then setRainLevel(settings.rainlevel) else resetRainLevel() end
	setCloudsEnabled(settings.cloudsenabled)
	if settings.sunsize then setSunSize(settings.sunsize) else resetSunSize() end
	if settings.moonsize then setMoonSize(settings.moonsize) else resetMoonSize() end
	closeMapSettings()
end

local function invalid(field)
	exports.dialogs:messageBox("Bad value", "Invalid " .. field .. " specified", false, "ERROR", "OK")
end

local function confirmMapSettings()
	for _, name in ipairs({"sunsize", "moonsize", "rainlevel"}) do
		local control = mapsettings[name]
		local value = control:getValue()
		if guiGetText(control.GUI.editField) ~= "" and not value then return invalid(name) end
		if name == "moonsize" and value and value % 1 ~= 0 then return invalid("moon size (whole numbers only)") end
	end
	local version = mapsettings.metaVersion:getValue() or ""
	if not (version:match("^%d+$") or version:match("^%d+%.%d+$") or version:match("^%d+%.%d+%.%d+$")) then
		return invalid('META "Version"')
	end
	local hour, minute = mapsettings.timeHour:getValue(), mapsettings.timeMinute:getValue()
	if not hour or not minute or hour > 23 or minute > 59 then return invalid("time") end
	local minimum = tonumber(mapsettings.minplayers:getValue())
	local maximum = tonumber(mapsettings.maxplayers:getValue())
	if not minimum or minimum < 0 or minimum % 1 ~= 0 then return invalid('"Minimum Players"') end
	if not maximum or maximum % 1 ~= 0 or minimum >= maximum then return invalid('"Maximum Players"') end

	for _, name in ipairs({"gamespeed", "gravity", "waveheight"}) do
		local value = tonumber(mapsettings[name]:getValue())
		if not value then
			mapsettings[name]:setValue(mapState.settings[name])
		elseif (name == "gamespeed" and (value < 0 or value > 10)) or (name == "gravity" and math.abs(value) > 1) then
			return invalid(name)
		end
	end
	if guiRadioButtonGetSelected(mapsettings.radioCustom) and not tonumber(mapsettings.customWeather:getValue()) then
		guiRadioButtonSetSelected(mapsettings.radioPreset, true)
		mapsettings_radioChange()
	end
	dumpMapSettings()
	setMapSettings()
	saveGamemodeSettings()
	closeMapSettings()
end

function createMapSettings()
	mapsettings.window		=	guiCreateWindow ( screenX/2 - 320, screenY/2 - 180, 640, 360, "MAP SETTINGS", false )
	guiSetVisible(mapsettings.window, false )
	guiWindowSetSizable ( mapsettings.window, false )

	local tabpanel = guiCreateTabPanel ( 0.02388, 0.09444, 0.9582, 0.81389, true, mapsettings.window )
	mapsettings.environmentTab = guiCreateTab("Environment",tabpanel)
	mapsettings.gamemodeSettingsTab = guiCreateTab("Gamemode settings",tabpanel)
	mapsettings.metaTab = guiCreateTab("Meta",tabpanel)
	mapsettings.gamemodesTab = guiCreateTab("Gamemodes",tabpanel)
	mapsettings.otherTab = guiCreateTab("Other",tabpanel)

	mapsettings.ok = guiCreateButton ( 0.5, 0.919444, 0.22857142, 0.05555555, "OK", true, mapsettings.window )
	mapsettings.cancel = guiCreateButton ( 0.780357142, 0.919444, 0.22857142, 0.05555555, "Cancel", true, mapsettings.window )

	mapsettings.removeMapElementData = editingControl.boolean:create{x = 0.02, y = 0.04, width = 0.33, height = 0.1, relative = true, parent = mapsettings.otherTab, label = "Remove element data"}
	local checkbox = mapsettings.removeMapElementData.GUI.checkbox
	local description = tooltip.Create(0, 0, "Clears element data after the map starts to reduce CPU and bandwidth use.\nLeave this off if scripts need to read data from map elements.")
	local hoverTimer, descriptionVisible
	function mapsettings.hideDescription()
		if isTimer(hoverTimer) then
			killTimer(hoverTimer)
		end
		if descriptionVisible then
			tooltip.FadeOut(description)
			descriptionVisible = false
		end
	end
	addEventHandler("onClientMouseEnter", checkbox, function()
		hoverTimer = setTimer(function()
			local x, y = getCursorPosition()
			if x then
				tooltip.SetPosition(description, x * screenX + 10, y * screenY + 10)
				tooltip.FadeIn(description, 5)
				descriptionVisible = true
			end
		end, 750, 1)
	end, false)
	addEventHandler("onClientMouseLeave", checkbox, mapsettings.hideDescription, false)

	local environment = mapsettings.environmentTab
	mapsettings.locked_time = editingControl.boolean:create{x = 0.26, y = 0.04, width = 0.2, height = 0.1, relative = true, parent = environment, label = "Locked time"}
	mapsettings.useLODs = editingControl.boolean:create{x = 0.46, y = 0.04, width = 0.2, height = 0.1, relative = true, parent = environment, label = "Use LODs"}
	mapsettings.cloudsenabled = editingControl.boolean:create{x = 0.67, y = 0.04, width = 0.3, height = 0.1, relative = true, parent = environment, label = "Clouds enabled"}
	addEventHandler("onClientGUIClick", mapsettings.cloudsenabled.GUI.checkbox, function()
		setCloudsEnabled(mapsettings.cloudsenabled:getValue())
	end, false)
	guiCreateMinimalLabel ( 0.02, 0.06, "Time:", true, environment )
	mapsettings.timeHour = editingControl.natural:create{x = 0.08, y = 0.04, width = 0.07, height = 0.11, relative = true, parent = environment, maxLength = 2, max = 23}
	mapsettings.timeMinute = editingControl.natural:create{x = 0.16, y = 0.04, width = 0.07, height = 0.11, relative = true, parent = environment, maxLength = 2, max = 59}
	local function handlerSetTime()
		local hour, minute = mapsettings.timeHour:getValue(), mapsettings.timeMinute:getValue()
		if hour and minute then setTime(hour, minute) end
	end
	mapsettings.timeHour:addChangeHandler(handlerSetTime)
	mapsettings.timeMinute:addChangeHandler(handlerSetTime)
	--
	guiCreateMinimalLabel ( 0.02, 0.2, "Weather:", true, environment )
	mapsettings.radioPreset = guiCreateRadioButton ( 0.12, 0.2, 0.1, 0.06, "Preset", true, environment )
	guiRadioButtonSetSelected ( mapsettings.radioPreset, true )
	addEventHandler ( "onClientGUIClick", mapsettings.radioPreset, mapsettings_radioChange )
	mapsettings.weather = editingControl.dropdown:create{x = 0.25, y = 0.2, width = 0.45, height = 0.07, dropWidth = 0.45, dropHeight = 0.8, relative = true, parent = environment, positive = true, maxLength = 3, rows = weather}
	mapsettings.weather:addChangeHandler(function(self) if self:getRow() then setWeather(self:getRow() - 1) end end )
	--
	mapsettings.radioCustom = guiCreateRadioButton ( 0.12, 0.32, 0.1, 0.06, "Custom", true, environment )
	mapsettings.customWeather = editingControl.natural:create{x = 0.25, y = 0.32, width = 0.08, height = 0.11, relative = true, parent = environment, positive = true, max = 255, enabled = false}
	mapsettings.customWeather:addChangeHandler(function(self) local value = self:getValue() or 0 setWeather(value) end )
	addEventHandler ( "onClientGUIClick", mapsettings.radioCustom, mapsettings_radioChange )
	--
	local function numberField(label, labelX, labelY, options)
		guiCreateMinimalLabel(labelX, labelY, label .. ":", true, environment)
		options.width, options.height = options.width or 0.08, 0.11
		options.parent, options.relative = environment, true
		return editingControl.number:create(options)
	end
	mapsettings.gamespeed = numberField("Gamespeed", 0.02, 0.50, {x = 0.16, y = 0.48})
	mapsettings.gravity = numberField("Gravity", 0.02, 0.68, {x = 0.16, y = 0.64})
	mapsettings.waveheight = numberField("Wave Height", 0.02, 0.86, {x = 0.16, y = 0.82, width = 0.1, min = 0, max = 100})
	mapsettings.minplayers = numberField("Minimum players", 0.35, 0.50, {x = 0.52, y = 0.48, maxLength = 3, max = 128})
	mapsettings.maxplayers = numberField("Maximum players", 0.35, 0.68, {x = 0.52, y = 0.64, maxLength = 3, min = 2, max = 128})
	mapsettings.rainlevel = numberField("Rain level", 0.35, 0.86, {x = 0.52, y = 0.82, min = 0, max = 10})
	mapsettings.rainlevel:addChangeHandler(function(self)
		local value = self:getValue()
		if value then setRainLevel(value) else resetRainLevel() end
	end)
	mapsettings.sunsize = numberField("Sun size", 0.67, 0.50, {x = 0.82, y = 0.48, width = 0.14, min = 0})
	mapsettings.moonsize = numberField("Moon size", 0.67, 0.68, {x = 0.82, y = 0.64, width = 0.14, min = 0, max = 255})
	guiCreateMinimalLabel(0.67, 0.86, "Blank rain/size = default", true, environment)
	mapsettings.sunsize:addChangeHandler(function(self)
		local value = self:getValue()
		if value then setSunSize(value) else resetSunSize() end
	end)
	mapsettings.moonsize:addChangeHandler(function(self)
		local value = self:getValue()
		if value and value % 1 == 0 then setMoonSize(value) else resetMoonSize() end
	end)
	mapsettings.waveheight:addChangeHandler(function(self)
		local value = self:getValue()
		if value then setWaveHeight(value) end
	end)

	--create the gamemode settings tab
	mapsettings.settingsList = guiCreateGridList ( 0.02, 0.02, 0.3, 0.95, true, mapsettings.gamemodeSettingsTab )
	guiGridListAddColumn ( mapsettings.settingsList, "Settings", 0.8 )
	guiGridListSetSortingEnabled ( mapsettings.settingsList, false )
	mapsettings.value = guiCreateLabel ( 0.34, 0.62, 1, 0.1, "Value:", true, mapsettings.gamemodeSettingsTab )
	mapsettings.friendlyName = guiCreateLabel ( 0.34, 0.02, 1, 0.1, "", true, mapsettings.gamemodeSettingsTab )
	guiLabelSetColor ( mapsettings.friendlyName, 255,255,255 )
	guiSetFont ( mapsettings.friendlyName, "clear-normal" )
	mapsettings.required = guiCreateLabel( 0.34, 0.09, 1, 0.1, "", true, mapsettings.gamemodeSettingsTab )
	guiSetFont ( mapsettings.required, "default-bold-small" )
	guiLabelSetColor ( mapsettings.required, 16, 108, 11 )
	mapsettings.description = guiCreateLabel( 0.34, 0.16, 0.65, 1, "", true, mapsettings.gamemodeSettingsTab )
	guiSetFont ( mapsettings.description, "default-small" )
	guiLabelSetHorizontalAlign ( mapsettings.description, "left", true )
	resetGamemodeEditor()
	addEventHandler("onClientGUIClick", mapsettings.settingsList, settingsListClicked, false)
	local function metaField(label, y, x, width, length)
		guiCreateMinimalLabel(0.02, y + 0.02, label .. ":", true, mapsettings.metaTab)
		return editingControl.string:create{
			x = x or 0.12, y = y, width = width or 0.3, height = 0.11,
			relative = true, parent = mapsettings.metaTab, maxLength = length or 30,
		}
	end
	mapsettings.metaName = metaField("Name", 0.04)
	mapsettings.metaAuthor = metaField("Author", 0.2)
	mapsettings.metaVersion = metaField("Version", 0.36)
	mapsettings.metaDescription = metaField("Description", 0.54, 0.16, 0.7, 60)

	mapsettings.availGamemodes, mapsettings.addedGamemodes = TransferLists.create(mapsettings.gamemodesTab, "gamemodes", 0.02, 0.95)
	--Add ok/cancel event handlers
	addEventHandler ( "onClientGUIClick", mapsettings.cancel, cancelMapSettings,false )
	addEventHandler ( "onClientGUIClick", mapsettings.ok, confirmMapSettings,false )
	---Hook the catalogs browser if it is launched
	addEventHandler("onClientControlBrowserLaunch", mapsettings.gamemodeSettingsTab,
		function ()
			mapsettings.hideDescription()
			guiSetVisible(mapsettings.window, false)
		end
	)
	addEventHandler("onClientControlBrowserClose", mapsettings.gamemodeSettingsTab,
		function ()
			guiSetVisible(mapsettings.window, true)
			guiSetInputEnabled(true)
		end
	)
end

function mapsettings_radioChange()
	local preset = guiRadioButtonGetSelected(mapsettings.radioPreset)
	mapsettings.weather:setEnabled(preset)
	mapsettings.customWeather:setEnabled(not preset)
	local weatherID = preset and mapsettings.weather:getRow() - 1 or mapsettings.customWeather:getValue()
	if weatherID then setWeather(weatherID) end
end
