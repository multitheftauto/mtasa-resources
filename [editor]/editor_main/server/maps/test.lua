local definitionState = EditorState.definitions
local mapState = EditorState.map

local g_restoreEDF
local g_default_spawnmaponstart,g_default_spawnmapondeath,g_default_welcometextonstart

local stopTestRequested = false
local testSettingsSaved = false
local testGamemode
local freeroamRes = getResourceFromName "freeroam"

local beginTest, stopTest, finishTestShutdown, restoreSettings

local function failTest(reason)
	triggerClientEvent(root, "saveloadtest_return", resourceRoot, "test", false, false, reason)
	if mapState.testPhase then
		mapState.testPhase = "failed"
		stopTest()
	end
	return false
end

addEventHandler ( "testResource", root,
function (gamemodeName)
	if ( client and not isPlayerAllowedToDoEditorAction(client, "test") ) then
		triggerClientEvent(client, "saveloadtest_return", client, "test", false, false, "You don't have permissions to enable test mode!")
		triggerClientEvent(client, "resumeGUI", resourceRoot)
		return false
	end
	if mapState.testPhase then
		return false
	end
	if isEditorSaving() or isEditorOpeningResource() then
		triggerClientEvent(client, "saveloadtest_return", client, "test", false, false, "Cannot begin test while a save or load is in progress")
		triggerClientEvent(client, "resumeGUI", resourceRoot)
		return false
	end
	if not freeroamRes then
		triggerClientEvent(client, "saveloadtest_return", client, "test", false, false, "'freeroam' not found. Test could not be started.")
		triggerClientEvent(client, "resumeGUI", resourceRoot)
		return false
	end
	g_restoreEDF = nil
	stopTestRequested = false
	mapState.testPhase = "preparing"
	setElementData(resourceRoot, "g_in_test", true)
	triggerClientEvent(root, "suspendGUI", resourceRoot)
	MapIO.saveTest(function(saved)
		if not saved then
			return failTest("Could not save the test map or its metadata.")
		end
		beginTest(gamemodeName)
	end)
end )

function beginTest(gamemodeName)
	local testMap = getResourceFromName(MapIO.testResource)
	if not mapmanager.isMap(testMap) then
		return failTest("Dummy 'editor_test' resource may be corrupted!")
	end
	mapState.testPhase = "starting"
	g_default_spawnmaponstart = get"freeroam.spawnmaponstart"
	g_default_spawnmapondeath = get"freeroam.spawnmapondeath"
	g_default_welcometextonstart = get"freeroam.welcometextonstart"
	testSettingsSaved = true
	setupMapSettings()
	disablePickups(false)

	if gamemodeName == nil then
		gamemodeName = mapState.lastTestGamemodeName
	end
	mapState.lastTestGamemodeName = gamemodeName
	set("*freeroam.welcometextonstart", "false")
	set("*freeroam.spawnmaponstart", "false")
	if gamemodeName then
		set("*freeroam.spawnmapondeath", "false")
	end
	if getResourceState(freeroamRes) ~= "running" and not startResource(freeroamRes, true) then
		return failTest("Could not start freeroam. Check editor_main's resource ACL permissions.")
	end

	local function startTestResources()
		if stopTestRequested then
			mapState.testPhase = "cancelled"
			stopTest()
			return
		end
		if gamemodeName then
			testGamemode = getResourceFromName(gamemodeName)
			local success, started = pcall(mapmanager.changeGamemode, testGamemode, testMap)
			if not success or not started then
				return failTest("Could not start the test gamemode. Check its map compatibility and editor_main's resource ACL permissions.")
			end
			mapState.testPhase = "gamemode"
		else
			if getResourceState(testMap) ~= "running" and not startResource(testMap, true) then
				return failTest("Could not start the test map. Check editor_main's resource ACL permissions.")
			end
			mapState.testPhase = "map"
		end
		for i, player in ipairs(getElementsByType("player")) do
			setElementDimension(player, 0)
		end
	end

	local gamemode = gamemodeName and getResourceFromName(gamemodeName)
	if gamemode and getResourceState(gamemode) == "running" and definitionState.loaded[gamemode] then
		g_restoreEDF = gamemode
		if not stopResource(gamemode) then
			g_restoreEDF = nil
			return failTest("Could not stop the gamemode's EDF resource. Check editor_main's resource ACL permissions.")
		end
		-- Resource shutdown must finish before starting it as a gamemode.
		setTimer(startTestResources, 50, 1)
	else
		startTestResources()
	end
end

addEvent("stopTest", true)
function stopTest()
	if client and not isPlayerAllowedToDoEditorAction(client, "test") then
		editor_gui.outputMessage("You don't have permissions to enable test mode!", client, 255, 0, 0)
		triggerClientEvent(client, "suspendGUI", resourceRoot)
		return
	end
	if not mapState.testPhase or mapState.testPhase == "stopping" then return end
	if mapState.testPhase == "preparing" or mapState.testPhase == "starting" then
		stopTestRequested = true
		return
	end
	mapState.testPhase = "stopping"
	stopResource(freeroamRes)
	if testGamemode then
		if mapmanager.getRunningGamemode() == testGamemode then
			mapmanager.stopGamemode()
		elseif getResourceState(testGamemode) == "running" then
			stopResource(testGamemode)
		end
		testGamemode = nil
	end
	local testRes = getResourceFromName(MapIO.testResource)
	if testRes and getResourceState(testRes) == "running" then
		stopResource(testRes)
	end
	if testSettingsSaved then
		restoreSettings()
		testSettingsSaved = false
	end
	disablePickups(true)

	-- Keep the test locked until resource shutdown and EDF restoration have finished.
	setTimer(finishTestShutdown, 50, 1)
end
addEventHandler("stopTest", root, stopTest)

function finishTestShutdown()
	if g_restoreEDF then
		blockMapManager(g_restoreEDF)
		edf.edfStartResource(g_restoreEDF)
		g_restoreEDF = nil
	end
	setupMapSettings()
	for index, player in ipairs(getElementsByType("player")) do
		local x, y, z = getElementPosition(player)
		spawnPlayer(player, x, y, z, 0, 0, 0, getWorkingDimension())
	end
	-- Sync the in-memory settings, including changes which have not been saved.
	triggerClientEvent(root, "syncMapSettings", root, mapState.settings)
	mapState.testPhase = false
	stopTestRequested = false
	setElementData(resourceRoot, "g_in_test", nil)
	triggerClientEvent(root, "resumeGUI", root)
	triggerEvent("editor.fullTestEnded", root)
end

function restoreSettings()
	set("*freeroam.spawnmaponstart", g_default_spawnmaponstart)
	set("*freeroam.spawnmapondeath", g_default_spawnmapondeath)
	set("*freeroam.welcometextonstart", g_default_welcometextonstart)
end

addEvent("onPollStart")
addEventHandler("onPollStart", root, function()
	if mapState.testPhase then
		stopTest()
		cancelEvent()
	end
end)
