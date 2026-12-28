local dumpTimer
local awaitingRestore = false
local dumpInterval = (tonumber(get("dumpSaveInterval") or 60) or 60) * 1000
local restoreMessage = "On-Exit-Save has loaded the most recent backup of the previously loaded map. Use 'new' to start a new map."

local function isEnabled()
	local value = get("enableDumpSave")
	return not value or value == "true"
end

-- An unreadable startup dump must survive until the user chooses another map.
local function resumeDumps()
	awaitingRestore = false
end
addEventHandler("onNewMap", root, resumeDumps)
addEventHandler("onMapOpened", root, resumeDumps)

function dumpSave()
	if awaitingRestore then return end
	if isEnabled() and not EditorState.map.testPhase and not isEditorOpeningResource() and not isEditorSaving() then
		quickSave(false, true)
	end
end
addCommandHandler("savedump", dumpSave)

local function maybeDumpSave()
	local lastSave = EditorState.map.lastQuickSave
	if not lastSave or getTickCount() - lastSave >= dumpInterval * 0.9 then
		dumpSave()
	end
end

local function scheduleAutosave(enabled)
	if isTimer(dumpTimer) then killTimer(dumpTimer) end
	dumpTimer = enabled and setTimer(maybeDumpSave, dumpInterval, 0) or nil
end

local function canManageBackups(account)
	if not account then return false end
	local user = "user." .. getAccountName(account)
	for _, name in ipairs(split(get("admingroup") or "Admin", string.byte(","))) do
		local group = aclGetGroup(name)
		if group and isObjectInACLGroup(user, group) then return true end
	end
	return false
end

local function showServerSettings(player, account)
	if canManageBackups(account) then
		triggerClientEvent(player, "enableServerSettings", player, isEnabled(), dumpInterval / 1000)
	end
end

local function refreshServerSettings()
	for _, player in ipairs(getElementsByType("player")) do
		showServerSettings(player, getPlayerAccount(player))
	end
end

addEventHandler("onClientGUILoaded", root, function()
	showServerSettings(source, getPlayerAccount(source))
end)

addEventHandler("onPlayerLogout", root, function()
	triggerClientEvent(source, "enableServerSettings", source)
end)

addEventHandler("onPlayerLogin", root, function(_, account)
	showServerSettings(source, account)
end)

addEvent("dumpSaveSettings", true)
addEventHandler("dumpSaveSettings", root, function(enabled, interval)
	if not client or not canManageBackups(getPlayerAccount(client)) then return end
	interval = tonumber(interval)
	if type(enabled) ~= "boolean" or not interval or interval < 1 or interval > 2147483 or interval ~= math.floor(interval) then return end
	if interval * 1000 == dumpInterval and enabled == isEnabled() then return end
	set("dumpSaveInterval", tostring(interval))
	set("enableDumpSave", tostring(enabled))
	dumpInterval = interval * 1000
	scheduleAutosave(enabled)
	refreshServerSettings()
end)

local function notifyFirstPlayer()
	editor_gui.outputMessage(restoreMessage, source, 255, 255, 0, 20000)
	removeEventHandler("onPlayerJoin", root, notifyFirstPlayer)
end

function MapIO.onDumpLoaded()
	if #getElementsByType("player") > 0 then
		editor_gui.outputMessage(restoreMessage, root, 255, 255, 0, 20000)
	else
		addEventHandler("onPlayerJoin", root, notifyFirstPlayer)
	end
end

function MapIO.startAutosave()
	if isEnabled() then
		if getResourceFromName(MapIO.dumpResource) then
			awaitingRestore = true
			if openResource(MapIO.dumpResource, true) == false then
				outputDebugString("Cannot read editor_dump. Backups paused until a map is opened or created.", 2)
			end
		else
			dumpSave()
		end
		scheduleAutosave(true)
	end
	refreshServerSettings()
end
