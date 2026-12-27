local editor = EditorState

local g_enableWorld = true

local g_dragTimer
local DRAG_MINIMUM_CLICK_TIME = 300
local DRAG_CURSOR_MINIMAL_DISTANCE = 5

local g_lastClick = { tick=getTickCount() }
local DOUBLE_CLICK_MAX_DELAY = 500 -- In ticks

function keyboardUndo()
	if getKeyState("lctrl") or getKeyState("rctrl") then
		return triggerServerEvent("doUndo", localPlayer)
	end
end

function keyboardRedo()
	if getKeyState("lctrl") or getKeyState("rctrl") then
		return triggerServerEvent("doRedo", localPlayer)
	end
end

-- selects element mouse is pointing to, or drops selected element (freecam mode)
function processFreecamClick(key, keyState)
	if editor.mode ~= editor.CAMERA_MODE then
		return
	end
	local drop
	if (not editor.suspended) then
		local clickedElement, targetX, targetY, targetZ = getTargetedElement()

		local camX, camY, camZ, lookX, lookY, lookZ = getCameraMatrix()
		local distance = math.sqrt((targetX - camX)^2 + (targetY - camY)^2 + (targetZ - camZ)^2)

		if clickedElement and (distance > editor.maxSelectDistance) then
			local elementType = (isElement(clickedElement) == true and ": " .. getElementType(clickedElement)) or ""
			outputDebugString("Cannot select out of range element" .. elementType .. " at distance: " .. distance)
			clickedElement = nil
		end
		processClick ( clickedElement, key, keyState, lookX, lookY, lookZ )
	end
end

function processClick ( clickedElement, key, keyState, lookX, lookY, lookZ )

    -- Hook for select a world building
	if handleWorldBuildingMode( keyState ) then
		return
	end

	if not isElement(clickedElement) then clickedElement = nil end
	if keyState == "down" then
		if ((getTickCount() - DOUBLE_CLICK_MAX_DELAY) <= g_lastClick.tick)
			and g_lastClick.key == key
			and g_lastClick.element == clickedElement then
			return processDoubleClick ( clickedElement, key )
		end
		g_lastClick = { key = key, element = clickedElement, tick = getTickCount()  }
		if clickedElement then
			g_dragTimer = setTimer ( function()
					editor.dragPosition.x = lookX
					editor.dragPosition.y = lookY
					editor.dragPosition.z = lookZ
					editor.dragElement = clickedElement
				end,
				DRAG_MINIMUM_CLICK_TIME,
				1
				)
		else
			editor.dragElement = nil
		end
		return
	end
	for k,timer in ipairs(getTimers()) do
		if timer == g_dragTimer then
			killTimer ( timer )
			g_dragTimer = nil
			break
		end
	end

	-- attach element
	if (clickedElement) then
		if (editor.selectedElement) then
			editor.dragElement = nil
			if editor.submode == editor.MOUSE_SUBMODE then
				dropElement(true,true) --Drop it, and stop here
				return
			end
		end

		if editor.selectedElement ~= clickedElement and isElementLocked(edf.edfGetAncestor(clickedElement)) then
			editor_gui.outputMessage("This element is locked, Press '"..editor.controls["lock_selected_element"]:upper().."' to unlock it.", 255,255,255)
			return false
		end

		if (key == "select_target_mouse") then
			selectElement(clickedElement, editor.MOUSE_SUBMODE, false, editor.selectedElement, editor.selectedElement)
		elseif (key == "select_target_keyboard") then
			selectElement(clickedElement, editor.KEYBOARD_SUBMODE, false, editor.selectedElement, editor.selectedElement)
		end
	elseif (editor.selectedElement) then
		if editor.submode == editor.MOUSE_SUBMODE then
			editor.dragElement = nil
			if (key == "select_target_mouse") then
				dropElement(true,true)
			elseif (key == "select_target_keyboard") then
				local reselect = editor.selectedElement
				selectElement(reselect, editor.KEYBOARD_SUBMODE, false, true, true)
			end
		else
			dropElement(true,true)
			editor.dragElement = nil
		end
	end
end

function processDoubleClick ( clickedElement, key )
	if not clickedElement then return end

	if editor.selectedElement ~= clickedElement and isElementLocked(edf.edfGetAncestor(clickedElement)) then
		editor_gui.outputMessage("This element is locked, Press '"..editor.controls["lock_selected_element"]:upper().."' to unlock it.", 255,255,255)
		return false
	end

	if triggerEvent ( "onClientElementDoubleClick", clickedElement, key ) then
		if key == "select_target_keyboard" then
			if ( selectElement(clickedElement, editor.KEYBOARD_SUBMODE) ) then
				editor_gui.openPropertiesBox(editor.selectedElement)
			end
		end
	end
end

-- Drag and drop
function processCursorMove(cursorX, cursorY, absoluteX, absoluteY, worldX, worldY, worldZ)
	if editor.dragElement then
		local distance = math.sqrt((absoluteX - editor.dragPosition.x)^2 + (absoluteY - editor.dragPosition.y)^2)
		if distance > DRAG_CURSOR_MINIMAL_DISTANCE
		then
			selectElement(editor.dragElement, editor.MOUSE_SUBMODE)
			editor.dragPosition = { }
			editor.dragElement = nil
		end
	end
end

-- selects element mouse is pointing to, or drops selected element (cursor mode)
function processCursorClick(button, keyState,cursorX, cursorY, worldX, worldY, worldZ, clickedElement)
	local clickedGUI
	if editor_gui then
		clickedGUI = editor_gui.guiGetMouseOverElement()
	end

	local key = getControlFromMouseKey(mouseButtonToKeyName(button))
	if ( clickedGUI ) or editor.suspended or not g_enableWorld or not key then
        maybeCancelWorldBuildingMode(keyState)
		return
	end

	local targetElement, targetX, targetY, targetZ = getTargetedElement(worldX, worldY, worldZ)
	clickedElement = targetElement or clickedElement

	if clickedElement then
		-- get start point of vector
		local camX, camY, camZ = getCameraMatrix()
		-- get end point of vector
		local hitX, hitY, hitZ = targetX, targetY, targetZ--worldX, worldY, worldZ
		local distance = math.sqrt((hitX - camX)^2 + (hitY - camY)^2 + (hitZ - camZ)^2)
		if (distance > editor.maxSelectDistance) then
			local elementType = (isElement(clickedElement) == true and ": " .. getElementType(clickedElement)) or ""
			outputDebugString("Cannot select out of range element" .. elementType .. " at distance: " .. distance)
			clickedElement = nil
		end
	end
	processClick ( clickedElement, key, keyState, cursorX, cursorY )
end

function mouseButtonToKeyName( buttonName )
	if buttonName == "left" then
		return "mouse1"
	elseif buttonName == "right" then
		return "mouse2"
	elseif buttonName == "middle" then
		return "mouse3"
	end
end

function getControlFromMouseKey( mouseKey )
	if mouseKey == editor.controls.select_target_keyboard then return "select_target_keyboard"
	elseif mouseKey == editor.controls.select_target_mouse then return "select_target_mouse"
	end
end

local function updateInputBindings(commandHandler, controlHandler, commandsOnly)
	commandHandler("clone", cloneSelectedElement)
	commandHandler("create", createElement_cmd)
	commandHandler("destroy", destroySelectedElement)
	commandHandler("delete", destroySelectedElement)
	commandHandler("lock", lockSelectedElement)
	if ( commandsOnly ) then
		return true
	end

	controlHandler("toggle_cursor", "down", toggleMode)
	controlHandler("pickup_selected_element", "down", pickupSelectedElement)
	controlHandler("destroy_selected_element", "down", destroySelectedElement)
	controlHandler("clone_selected_element", "down", cloneSelectedElement)
	controlHandler("drop_selected_element", "down", dropElement)
	controlHandler("undo", "down", keyboardUndo)
	controlHandler("redo", "down", keyboardRedo)
	controlHandler("high_sensitivity_mode", "down", toggleSensitivityMode)
	controlHandler("lock_selected_element", "down", lockSelectedElement)
	controlHandler("local_move_space_mode", "down", toggleLocalMoveSpaceMode)
end

function bindInput(commandsOnly)
	return updateInputBindings(addCommandHandler, bindControl, commandsOnly)
end

function unbindInput(commandsOnly)
	return updateInputBindings(removeCommandHandler, unbindControl, commandsOnly)
end

function setWorldClickEnabled ( bool )
	g_enableWorld = bool
	return true
end

function toggleEditorKeys ( bool )
	if bool then
		bindControl("toggle_cursor", "down", toggleMode) --possibly add a check to check if its already bound
	else
		unbindControl("toggle_cursor", "down", toggleMode) --possibly add a check to check if its already bound
	end
end

function toggleLocalMoveSpaceMode()
	Movement.keyboard.toggleLocalMoveSpace()
end
