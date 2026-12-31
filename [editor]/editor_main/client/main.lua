local editor = EditorState

local START_X, START_Y, START_Z = 2483, -1666, 21
local START_LOOKX, START_LOOKY, START_LOOKZ = 2483, -1566, 21

local started = false
local previousAmbientSound

function startEditor()
	if started then return end
	if getElementData(resourceRoot, "g_in_test") then
		setElementData(localPlayer, "waitingToStart", true, false)
		return
	end
	if not isInterfaceLoaded() then return end
	started = true
	removeEventHandler("onClientResourceStart", root, startEditor)
	setElementData(localPlayer, "waitingToStart", nil, false)
	engineSetAsynchronousLoading(false, true)
	setAmbientSoundEnabled("gunfire", false)
	loadRotationFixXML()
	setWorkingInterior(0)
	disableCharacterSounds()
	attachPlayers(true)

	-- set up camera and submodes
	createCrosshair()
	setCameraMatrix(START_X, START_Y, START_Z,START_LOOKX, START_LOOKY, START_LOOKZ)
	setMode(editor.CAMERA_MODE)

	fadeCamera(true, 2)

	bindInput()

	initializeStreamedElements()
	initializeColPatches()
end

addEventHandler("onClientResourceStart", root, startEditor)

local function restoreAmbientSound()
	if previousAmbientSound ~= nil then
		setAmbientSoundEnabled("general", previousAmbientSound)
		previousAmbientSound = nil
	end
end

function stopEditor()
	restoreAmbientSound()
	if not started then return end
	attachPlayers(false)
	engineSetAsynchronousLoading ( true, false )
	resetWorldSounds()
end
addEventHandler("onClientResourceStop", resourceRoot, stopEditor)

function disableGameHUD()
	setPlayerHudComponentVisible("area_name", false)
	setPlayerHudComponentVisible("armour", false)
	setPlayerHudComponentVisible("breath", false)
	setPlayerHudComponentVisible("clock", false)
	setPlayerHudComponentVisible("health", false)
	setPlayerHudComponentVisible("money", false)
	setPlayerHudComponentVisible("vehicle_name", false)
	setPlayerHudComponentVisible("weapon", false)
end

function getWorkingInterior()
	return editor.workingInterior
end

function setWorkingInterior( interior )
	setCameraInterior( interior )
	setElementInterior(localPlayer, interior)
	editor.workingInterior = interior
	return true
end

function setEnvironmentSounds(windEnabled, waterEnabled)
	setWorldSoundEnabled(0, 0, windEnabled, true)
	setWorldSoundEnabled(0, 29, windEnabled, true)
	setWorldSoundEnabled(0, 30, windEnabled, true)

	-- Water shares the general ambient sound channel.
	if waterEnabled then
		restoreAmbientSound()
	else
		if previousAmbientSound == nil then
			previousAmbientSound = isAmbientSoundEnabled("general")
		end
		setAmbientSoundEnabled("general", false)
	end
end

function disableCharacterSounds()
	-- CJ stealth breathing, fall screaming etc.
	setWorldSoundEnabled ( 25, false )
	local getOption = editor_gui and editor_gui.sx_getOptionData
	if getOption then
		setEnvironmentSounds(not getOption("disableWindSound"), not getOption("disableWaterSound"))
	end
end
