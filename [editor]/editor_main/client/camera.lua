local editor = EditorState

local g_suspendedCamera = {}

function toggleMode(key, keyState)
	if (editor.mode == editor.CAMERA_MODE) then
		setMode(editor.CURSOR_MODE)
	else
		setMode(editor.CAMERA_MODE)
	end
end

-- sets the camera mode to cursor or freecam
function setMode(newMode)
	if editor.suspended then
		return
	end

	if not isElement(editor.selectedElement) then
		editor.selectedElement = nil
	end

	if newMode == editor.CAMERA_MODE then
		if (editor.selectedElement and editor.submode == editor.MOUSE_SUBMODE) then
			Movement.cursor.detachElement()
			Movement.sync(editor.selectedElement, editor.selectedPart)
			showCursor(false)
			Movement.freecam.attachElement(edf.edfGetHandle(editor.selectedElement) or editor.selectedElement)
		else
			showCursor(false)
		end

		triggerEvent("onFreecamMode", root)
		freecam.setFreecamEnabled(false, false, false, true)

		bindControl("select_target_mouse", "both", processFreecamClick)
		bindControl("select_target_keyboard", "both", processFreecamClick)

		if editor.mode == editor.CURSOR_MODE then
			removeEventHandler("onClientCursorMove", root, processCursorMove)
			removeEventHandler("onClientClick", root, processCursorClick)
		end

		showCrosshair(true,true)
		editor.mode = newMode

		return true
	elseif newMode == editor.CURSOR_MODE then
		if (editor.selectedElement and editor.submode == editor.MOUSE_SUBMODE) then
			Movement.freecam.detachElement()
			Movement.sync(editor.selectedElement, editor.selectedPart)
			showCursor(true)
			Movement.cursor.attachElement(edf.edfGetHandle(editor.selectedElement) or editor.selectedElement)
		else
			showCursor(true)
		end

		triggerEvent("onCursorMode", root)
		freecam.setFreecamDisabled(true)

		addEventHandler("onClientCursorMove", root, processCursorMove)
		addEventHandler("onClientClick", root, processCursorClick)

		if editor.mode == editor.CAMERA_MODE then
			unbindControl("select_target_mouse", "both", processFreecamClick)
			unbindControl("select_target_keyboard", "both", processFreecamClick)
		end

		showCrosshair(false)
		editor.mode = newMode

		return true
	else
		error("Requested mode is invalid", 2)
	end
end

function getMode()
	return editor.mode
end

function suspend(leavePlayersAttached)
	if editor.suspended then
		return false
	end

	outputConsole("Suspending editor_main.")

	Movement.getForSubmode(editor.submode).disable()
	unbindInput(true)
	triggerEvent("onEditorSuspended",root)
	editor_gui.setGUIShowing(false)
	showCrosshair(false,false)

	if (editor.mode == editor.CAMERA_MODE) then
		triggerEvent("doSetFreecamDisabled", root, true)
		unbindControl("select_target_mouse", "both", processFreecamClick)
	elseif (editor.mode == editor.CURSOR_MODE) then
		showCursor(false,false)
	end
	g_suspendedCamera = { getCameraMatrix() }
	if not leavePlayersAttached then
		attachPlayers(false)
	end
	editor.suspended = true
end

function resume(dontEnableMove)
	if (not editor.suspended) then
		return false
	end

	outputConsole("Resuming editor_main.")

	if editor.submode == editor.MOUSE_SUBMODE and editor.mode == editor.CAMERA_MODE then
		bindControl("select_target_mouse", "both", processFreecamClick)
		bindControl("select_target_keyboard", "both", processFreecamClick)
	end

	if editor.selectedPart and not dontEnableMove then
		Movement.getForSubmode(editor.submode).enable()
	end
	bindInput(true)
	triggerEvent("onEditorResumed",root)
	editor_gui.setGUIShowing(true)

	setElementInterior ( localPlayer, getWorkingInterior() )
	setCameraInterior ( getWorkingInterior() )
	setCameraMatrix ( unpack(g_suspendedCamera) )

	if (editor.mode == editor.CAMERA_MODE) then
		triggerEvent("doSetFreecamEnabled", root, false, false, false, true)
		showCrosshair(true,true)
	elseif (editor.mode == editor.CURSOR_MODE) then
		showCursor(true)
		showCrosshair(false,true)
	end
	attachPlayers(true)
	disableCharacterSounds()
	editor.suspended = false
end
