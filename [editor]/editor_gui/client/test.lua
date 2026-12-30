local mapState = GUIState.map
local window, list
local lastGamemode, lastGridGamemode
local mode, pending
local restoreColPatch
local disabledCollisions, disabledControls = {}, {}

local function setColPatchForTest(active)
	if active then restoreColPatch = sx_getOptionData("enableColPatch") end
	if restoreColPatch then editor_main.toggleColPatch(not active) end
	if not active then restoreColPatch = nil end
end

local function preventDamage()
	cancelEvent()
end

local function setBasicTest(active)
	if active then
		addEventHandler("onClientPlayerDamage", localPlayer, preventDamage)
	else
		removeEventHandler("onClientPlayerDamage", localPlayer, preventDamage)
	end
	for _, control in ipairs({"fire", "enter_exit", "enter_passenger"}) do
		if active and isControlEnabled(control) then
			disabledControls[control] = true
			toggleControl(control, false)
		elseif not active and disabledControls[control] then
			toggleControl(control, true)
			disabledControls[control] = nil
		end
	end
	if active then
		for _, object in ipairs(getElementsByType("object")) do
			if getElementData(object, "collisions") == "false" and getElementCollisionsEnabled(object) then
				if setElementCollisionsEnabled(object, false) then table.insert(disabledCollisions, object) end
			end
		end
	else
		for _, object in ipairs(disabledCollisions) do
			if isElement(object) then setElementCollisionsEnabled(object, true) end
		end
		disabledCollisions = {}
	end
	setColPatchForTest(active)
end

local function suspendEditor()
	guiSetVisible(window, false)
	guiSetInputEnabled(false)
	freezeTime(false)
	editor_main.showCursor(false)
	engineSetAsynchronousLoading(true, false)
	editor_main.suspend()
end

local function resumeEditor()
	pending = false
	removeCommandHandler("stoptest", stopTest)
	local previous = mode
	mode = nil
	if getElementData(localPlayer, "waitingToStart") then
		setElementData(localPlayer, "waitingToStart", nil, false)
		editor_main.startEditor()
		setGUIShowing(true)
		return
	end
	if not previous then return end
	if previous == "basic" then setBasicTest(false) end
	local settings = mapState.settings
	freezeTime(true, settings.timeHour, settings.timeMinute)
	setWeather(settings.weather)
	setElementDimension(localPlayer, editor_main.getWorkingDimension())
	fadeCamera(true)
	setWorldClickEnabled(true)
	engineSetAsynchronousLoading(false, true)
	editor_main.resume(true)
	if previous == "full" then
		setCloudsEnabled(settings.cloudsenabled)
		if settings.rainlevel then setRainLevel(settings.rainlevel) else resetRainLevel() end
		GUIState.tutorial.advance("testEnded")
	end
end
addEvent("resumeGUI", true)
addEventHandler("resumeGUI", root, resumeEditor)

function stopTest()
	if pending or mode ~= "full" then return end
	pending = true
	triggerServerEvent("stopTest", localPlayer)
end

addEvent("suspendGUI", true)
addEventHandler("suspendGUI", root, function()
	pending = false
	if mode == "full" then return end
	if mode == "basic" then
		setBasicTest(false)
	else
		suspendEditor()
	end
	mode = "full"
	GUIState.tutorial.advance("testStarted")
	bindControl("toggle_test", "down", stopTest)
	addCommandHandler("stoptest", stopTest)
end)

local function basicTest()
	if pending or mode == "full" then return end
	if mode == "basic" then return resumeEditor() end
	editor_main.dropElement()
	suspendEditor()
	mode = "basic"
	setCameraTarget(localPlayer)
	setBasicTest(true)
	outputChatBox("Press " .. GUIState.controls.toggle_basictest .. " to leave basic test", 0, 255, 0)
	bindControl("toggle_basictest", "down", basicTest)
end

local function startFullTest(gamemode)
	if mode or pending then return end
	pending = true
	lastGamemode = gamemode ~= "<None>" and gamemode or false
	editor_main.dropElement()
	triggerServerEvent("testResource", localPlayer, lastGamemode)
end

local function quickTest()
	if mode == "full" then return stopTest() end
	if pending or mode or (GUIState.tutorial.block and GUIState.tutorial.step.wait ~= "testStarted") or guiGetVisible(window) then return end
	local grid = mapState.controls.addedGamemodes
	local count = guiGridListGetRowCount(grid)
	local gamemode = count > 0 and guiGridListGetItemText(grid, count - 1, 1)
	if gamemode ~= lastGridGamemode then
		lastGamemode, lastGridGamemode = gamemode, gamemode
	end
	startFullTest(lastGamemode)
end

local function showDialog(visible)
	setGUIShowing(not visible)
	guiSetInputEnabled(visible)
	setWorldClickEnabled(not visible)
	guiSetVisible(window, visible)
end

function testShowDialog()
	if mode or pending then return end
	showDialog(true)
	guiGridListClear(list)
	local selected = guiGridListAddRow(list)
	guiGridListSetItemText(list, selected, 1, "<None>", false, false)
	for _, name in ipairs(mapState.settings.addedGamemodes) do
		local row = guiGridListAddRow(list)
		guiGridListSetItemText(list, row, 1, name, false, false)
		if name == lastGamemode then selected = row end
	end
	guiGridListSetSelectedItem(list, selected, 1)
	return true
end

function createTestDialog()
	window = guiCreateWindow(GUIState.screenX / 2 - 110, GUIState.screenY / 2 - 145, 220, 290, "TEST", false)
	list = guiCreateGridList(0.02, 0.08, 0.98, 0.75, true, window)
	guiGridListAddColumn(list, "Gamemodes", 0.8)
	guiSetVisible(window, false)
	local function button(x, width, label, handler)
		local control = guiCreateButton(x, 0.84, width, 0.12, label, true, window)
		addEventHandler("onClientGUIClick", control, handler, false)
	end
	button(0.02, 0.30, "Basic Test", basicTest)
	button(0.35, 0.29, "Full Test", function()
		local row = guiGridListGetSelectedItem(list)
		if row ~= -1 then startFullTest(guiGridListGetItemText(list, row, 1)) end
	end)
	button(0.65, 0.30, "Cancel", function()
		if not mode and not pending then showDialog(false) end
	end)
	if getElementData(localPlayer, "waitingToStart") then
		mode = "full"
		addCommandHandler("stoptest", stopTest)
	end
	bindControl("toggle_test", "down", quickTest)
	bindControl("toggle_basictest", "down", basicTest)
end

local function freeroamStarting(resource)
	if resource ~= getResourceFromName("freeroam") then return end
	local message = "Editor test mode enabled.  Press F1 to show/hide controls"
	for i, vehicle in ipairs(getElementsByType("vehicle")) do
		if (getVehicleType(vehicle) == "Train" and getElementDimension(vehicle) == getElementDimension(localPlayer)) then
			message = message.." (Any trains are moved to the nearest track)"
			break
		end
	end
	outputMessage ( message, 0, 180, 0, 7000 )
	local button = freeroam.appendControl ( "wndMain", {"btn", text="Stop testing"})
	addEventHandler ( "onClientGUIClick",button,stopTest, false )
	local workingInterior = editor_main.getWorkingInterior()
	setElementInterior(localPlayer,workingInterior)
	setCameraInterior(workingInterior)
	setColPatchForTest(true)
end
addEventHandler("onClientResourceStart", root, freeroamStarting)

addEventHandler("onClientResourceStop", root, function(resource)
	if resource == getResourceFromName("freeroam") then setColPatchForTest(false) end
end)

addEventHandler("syncMapSettings", root, function(_, mapChanged)
	if mapChanged then lastGamemode, lastGridGamemode = nil, nil end
end)

function isTesting()
	local editor = getResourceFromName("editor_main")
	if not editor or getResourceState(editor) ~= "running" then return false end
	return mode == "basic" or not not getElementData(getResourceRootElement(editor), "g_in_test")
end
