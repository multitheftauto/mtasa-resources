local dialog = GUIState.options
local screenX, screenY = GUIState.screenX, GUIState.screenY

local tabpanel
local backup

local function controlHeight(option)
	return option.min and 0.175 or 0.09
end

local function createControl(parent, option, x, y)
	local info = {parent = parent, relative = true, x = x, y = y, width = 0.45, height = 0.09}
	if option.rows then
		guiCreateMinimalLabel(x, y + 0.01, 0.26, 0.08, option.label, true, parent)
		local height = math.min(0.96 - y, 0.12 + #option.rows * 0.075)
		local combo = guiCreateComboBox(x + 0.27, y, 0.18, height, "", true, parent)
		local indices = {}
		for _, label in ipairs(option.rows) do
			indices[label] = guiComboBoxAddItem(combo, label)
		end
		dialog[option.name] = {
			setValue = function(_, value) guiComboBoxSetSelected(combo, indices[tostring(value)]) end,
			getValue = function() return option.rows[guiComboBoxGetSelected(combo) + 1] end,
		}
	elseif option.min then
		guiCreateMinimalLabel(x, y, info.width, 0.08, option.label, true, parent)
		info.y, info.height = y + 0.065, 0.11
		info.min, info.max = option.min, option.max
		dialog[option.name] = editingControl.slider:create(info)
	else
		info.label = option.label
		dialog[option.name] = editingControl.boolean:create(info)
	end
end

local function showBackupSettings()
	if not backup or not tabpanel then return end
	if not dialog.serverTab then
		local parent = guiCreateTab("Server Settings", tabpanel)
		dialog.serverTab = parent
		dialog.enableDumpSave = editingControl.boolean:create{
			x = 0.02, y = 0.02, width = 0.35, height = 0.1, relative = true,
			parent = parent, label = "Enable Map Backup"
		}
		guiCreateMinimalLabel(0.02, 0.14, 1, 0.1, "Map Backup Interval (seconds):", true, parent)
		dialog.dumpSaveInterval = editingControl.integer:create{
			x = 0.02, y = 0.2, width = 0.3, height = 0.07, relative = true, parent = parent
		}
	end
	guiSetEnabled(dialog.serverTab, true)
	dialog.enableDumpSave:setValue(backup.enabled)
	dialog.dumpSaveInterval:setValue(backup.interval)
end

addEvent("enableServerSettings", true)
addEventHandler("enableServerSettings", root, function(enabled, interval)
	if enabled == nil then
		backup = nil
		if dialog.serverTab then guiSetEnabled(dialog.serverTab, false) end
		return
	end
	backup = {enabled = enabled, interval = interval}
	showBackupSettings()
end)

function Options.open()
	Options.resetControls()
	showBackupSettings()
	guiSetVisible(dialog.window, true)
	setGUIShowing(false)
	guiSetInputEnabled(true)
	setWorldClickEnabled(false)
end

local function closeDialog()
	guiSetVisible(dialog.window, false)
	setGUIShowing(true)
	guiSetInputEnabled(false)
	setWorldClickEnabled(true)
end

local function confirmSettings()
	if backup then
		local enabled = dialog.enableDumpSave:getValue()
		local interval = tonumber(dialog.dumpSaveInterval:getValue())
		if not interval or interval < 1 or interval > 2147483 then
			outputMessage("Enter a backup interval from 1 to 2147483 seconds.", 255, 0, 0)
			return
		end
		if enabled ~= backup.enabled or interval ~= backup.interval then
			triggerServerEvent("dumpSaveSettings", root, enabled, interval)
			backup = {enabled = enabled, interval = interval}
		end
	end
	Options.confirm()
	closeDialog()
end

function createOptionsDialog()
	dialog.window = guiCreateWindow(screenX / 2 - 320, screenY / 2 - 180, 640, 360, "OPTIONS", false)
	guiWindowSetSizable(dialog.window, false)
	guiSetVisible(dialog.window, false)
	tabpanel = guiCreateTabPanel(0.024, 0.094, 0.952, 0.814, true, dialog.window)
	for _, tab in ipairs(Options.tabs) do
		local parent = guiCreateTab(tab.title, tabpanel)
		for index, column in ipairs(tab) do
			local x, y = 0.02 + (index - 1) * 0.5, 0.02
			local height = 0
			for _, option in ipairs(column) do
				height = height + controlHeight(option)
			end
			local gap = math.max(0, math.min(0.03, (0.96 - height) / math.max(1, #column - 1)))
			for _, option in ipairs(column) do
				createControl(parent, option, x, y)
				y = y + controlHeight(option) + gap
			end
		end
	end
	showBackupSettings()

	dialog.ok = guiCreateButton(0.50, 0.92, 0.22, 0.055, "OK", true, dialog.window)
	dialog.cancel = guiCreateButton(0.76, 0.92, 0.22, 0.055, "Cancel", true, dialog.window)
	dialog.restoreDefaults = guiCreateButton(0.02, 0.92, 0.23, 0.055, "Restore defaults", true, dialog.window)
	addEventHandler("onClientGUIClick", dialog.ok, confirmSettings, false)
	addEventHandler("onClientGUIClick", dialog.cancel, function()
		Options.resetControls()
		closeDialog()
	end, false)
	addEventHandler("onClientGUIClick", dialog.restoreDefaults, function()
		Options.resetControls(true)
	end, false)
	Options.load()
end
