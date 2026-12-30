local mapState = GUIState.map
local controls = mapState.controls
local fields = {
	"locked_time", "useLODs", "removeMapElementData", "timeHour", "timeMinute",
	"gamespeed", "gravity", "waveheight", "rainlevel", "cloudsenabled", "sunsize", "moonsize", "minplayers", "maxplayers",
	"metaAuthor", "metaDescription", "metaName", "metaVersion",
}
local lists = {"availGamemodes", "addedGamemodes"}

function freezeTime(enabled, hour, minute)
	if enabled then
		setTime(hour, minute)
		setMinuteDuration(2147483647)
	else
		setMinuteDuration(1000)
		if hour and minute then return setTime(hour, minute) end
	end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	freezeTime(true, 12, 0)
end)

addEvent("syncMapSettings", true)
addEventHandler("syncMapSettings", root, function(settings)
	mapState.settings = settings
	freezeTime(true, settings.timeHour, settings.timeMinute)
	refreshGamemodeSettings()
	setMapSettings()
end)

function dumpMapSettings()
	local settings = mapState.settings
	for _, name in ipairs(fields) do
		settings[name] = controls[name]:getValue()
		if (name == "rainlevel" or name == "sunsize" or name == "moonsize") and settings[name] == nil then settings[name] = false end
	end
	for _, name in ipairs(lists) do
		settings[name] = TransferLists.read(controls[name])
	end
	settings.weather = guiRadioButtonGetSelected(controls.radioPreset)
		and controls.weather:getRow() - 1 or controls.customWeather:getValue()
end

function setMapSettings()
	local settings = mapState.settings
	for _, name in ipairs(fields) do
		if settings[name] ~= nil then controls[name]:setValue(settings[name]) end
	end
	for _, name in ipairs(lists) do
		TransferLists.fill(controls[name], settings[name])
	end
	local weather = tonumber(settings.weather)
	if not weather then return end
	if weather > 19 then
		guiRadioButtonSetSelected(controls.radioCustom, true)
		controls.customWeather:setValue(weather)
	else
		guiRadioButtonSetSelected(controls.radioPreset, true)
		guiSetText(controls.customWeather.GUI.editField, "")
		controls.weather:setValue(weather + 1)
	end
	mapsettings_radioChange()
end
