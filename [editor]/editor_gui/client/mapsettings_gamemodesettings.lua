local mapState = GUIState.map
local controls = mapState.controls
local definitions = {}
local rows, values = {}, {}
local selected, widget

local function finishSetting()
	if not widget then return end
	local value = widget:getValue()
	if value == "" or value == nil then value = rows[selected].default end
	values[selected] = value
	widget:destroy()
	selected, widget = nil, nil
end

local function showDetails(visible)
	for _, name in ipairs({"description", "value", "required", "friendlyName"}) do
		guiSetVisible(controls[name], visible)
	end
end

function settingsListClicked()
	local row = guiGridListGetSelectedItem(controls.settingsList)
	if row == selected then return end
	finishSetting()
	local data = rows[row]
	showDetails(data ~= nil)
	if not data then return end
	guiSetText(controls.required, data.required and "REQUIRED" or "Optional")
	guiSetText(controls.friendlyName, data.friendlyname or data.internalName)
	guiSetText(controls.description, data.description or "")

	local options = {x = 208, y = 182, label = "Enabled", parent = controls.gamemodeSettingsTab}
	local kind = gettok(data.datatype, 1, 58)
	if kind == "element" or kind == "selection" then
		local key = kind == "element" and "types" or "validvalues"
		options[key] = split(gettok(data.datatype, 2, 58) or kind, 44)
	else
		kind = data.datatype
	end
	selected = row
	widget = editingControl[kind]:create(options)
	if values[row] ~= nil then widget:setValue(values[row]) end
end

function resetGamemodeEditor()
	finishSetting()
	showDetails(false)
	guiGridListSetSelectedItem(controls.settingsList, -1, -1)
end

local function remember(saved, dataByRow, valuesByRow)
	if not dataByRow then return end
	for index, value in pairs(valuesByRow or {}) do
		local data = dataByRow[index]
		if data and data.resourceName and data.internalName then
			saved[data.resourceName] = saved[data.resourceName] or {}
			saved[data.resourceName][data.internalName] = value
		end
	end
end

function refreshGamemodeSettings(keepDraft)
	resetGamemodeEditor()
	local list = controls.settingsList
	local settings = mapState.settings
	local saved = {}
	remember(saved, settings.rowData, settings.gamemodeSettings)
	if keepDraft then remember(saved, rows, values) end
	rows, values = {}, {}
	guiGridListClear(list)
	for resource, definitionsByName in pairs(definitions) do
		if next(definitionsByName) then
			guiGridListSetItemText(list, guiGridListAddRow(list), 1, resource, true, false)
			for name, data in pairs(definitionsByName) do
				local row = guiGridListAddRow(list)
				guiGridListSetItemText(list, row, 1, name, false, false)
				data.resourceName, data.internalName = resource, name
				rows[row] = data
				local value = data.default
				if settings.newSettings and settings.newSettings[name] ~= nil then value = settings.newSettings[name] end
				if saved[resource] and saved[resource][name] ~= nil then
					value = saved[resource][name]
				elseif not settings.rowData and settings.gamemodeSettings and settings.gamemodeSettings[row] ~= nil then
					value = settings.gamemodeSettings[row]
				end
				values[row] = value
			end
		end
	end
	if not next(rows) then
		guiGridListSetItemText(list, guiGridListAddRow(list), 1, "No Settings definitions", true, false)
	end
end

function saveGamemodeSettings()
	resetGamemodeEditor()
	mapState.settings.rowData = rows
	mapState.settings.gamemodeSettings = {}
	for row, value in pairs(values) do mapState.settings.gamemodeSettings[row] = value end
	triggerServerEvent("doSaveMapSettings", localPlayer, mapState.settings)
end

-- A definition notification is not a user edit. Only OK submits settings.
addEventHandler("doLoadEDF", root, function(edf, resource)
	definitions[resource] = edf.settings
	refreshGamemodeSettings(true)
end)

addEventHandler("doUnloadEDF", root, function(resource)
	definitions[resource] = nil
	refreshGamemodeSettings(true)
end)

addEventHandler("saveloadtest_return", root, function(command)
	if command == "new" then refreshGamemodeSettings() end
end)
