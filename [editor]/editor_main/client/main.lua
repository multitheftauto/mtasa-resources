local editor = EditorState

local START_X, START_Y, START_Z = 2483, -1666, 21
local START_LOOKX, START_LOOKY, START_LOOKZ = 2483, -1566, 21

setCloudsEnabled(false) -- We don't need clouds.
setAmbientSoundEnabled("gunfire", false) -- We don't need random gun shots.

function startWhenLoaded()
	engineSetAsynchronousLoading ( false, true )
	if getElementData(resourceRoot,"g_in_test") then
		setElementData ( localPlayer, "waitingToStart", true, false )
		return
	end
	if isInterfaceLoaded() then
		removeEventHandler("onClientResourceStart", root, startWhenLoaded)
		loadRotationFixXML()
		startEditor()
	end
end
addEventHandler("onClientResourceStart", root, startWhenLoaded)

function startEditor()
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
	loadColPatchArchive()
	loadColPatchPlacements()
end

function stopEditor()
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

function disableCharacterSounds()
	-- CJ stealth breathing, fall screaming etc.
	setWorldSoundEnabled ( 25, false )
end
