local editor = EditorState

local g_enableWorld = true

local press, lastClick
local DRAG_MINIMUM_CLICK_TIME = 300
local DOUBLE_CLICK_MAX_DELAY = 500
local CURSOR_DRAG_PIXELS, CAMERA_DRAG_DISTANCE = 5, 2

function editor.cancelClick()
	editor.cancelAreaResize()
	editor.cancelShapeResize()
	if editor.box then editor.cancelBox() end
	press, lastClick = nil, nil
end

addEventHandler("onFreecamMode", root, editor.cancelClick)
addEventHandler("onCursorMode", root, editor.cancelClick)
addEventHandler("onClientMTAFocusChange", root, editor.cancelClick)
local function cancelRemovedClick()
	if press and (press.element == source or press.ancestor == source) then editor.cancelClick() end
	if lastClick and (lastClick.element == source or lastClick.ancestor == source) then lastClick = nil end
end
addEventHandler("onClientElementDestroy", root, cancelRemovedClick)
addEventHandler("onClientElementDestroyed", root, cancelRemovedClick)

function keyboardUndo()
	if editor.modifierDown("history") then
		if editor.polygonDraft then return editor.undoPolygonPoint() end
		if Group.active then return dropElement(true, false, "undo") end
		return triggerServerEvent("doUndo", localPlayer)
	end
end

function keyboardRedo()
	if editor.modifierDown("history") then
		if Group.active then return dropElement(true, false, "redo") end
		return triggerServerEvent("doRedo", localPlayer)
	end
end

-- selects element mouse is pointing to, or drops selected element (freecam mode)
function processFreecamClick(key, keyState)
	if editor.mode ~= editor.CAMERA_MODE then
		return
	end
	if not editor.suspended and g_enableWorld then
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

	if not isElement(clickedElement) then clickedElement = nil end
	if keyState == "down" then
		if handleWorldBuildingMode(keyState) then
			editor.cancelClick()
			return
		end
		if key == "select_target_keyboard" and isMultiSelectDown() then
			editor.cancelClick()
			if editor.mode == editor.CURSOR_MODE then
				-- Defer the toggle until release so a drag can start on a selected element.
				press = {key = key, element = clickedElement, x = lookX, y = lookY}
				editor.box = press
			elseif clickedElement then
				Group.toggle(clickedElement)
			end
			return
		end
		if editor.box then editor.cancelClick() end
		if editor.selectedElement and editor.modifierDown("clone_drop") then
			editor.cancelClick()
			return dropElement(true, true)
		end
		local now = getTickCount()
		press = {key = key, element = clickedElement, tick = now, x = lookX, y = lookY, z = lookZ}
		if clickedElement then press.ancestor = edf.edfGetAncestor(clickedElement) end
		if not Group.active and clickedElement and lastClick and lastClick.key == key and lastClick.element == clickedElement
			and now - lastClick.tick <= DOUBLE_CLICK_MAX_DELAY then
			lastClick = nil
			if key == "select_target_keyboard" then press = nil end
			return processDoubleClick(clickedElement, key)
		end
		lastClick = nil
		return
	end
	if not press or press.key ~= key then return end
	if editor.box then
		editor.updateDrag(lookX, lookY)
		local box = editor.box
		editor.cancelClick()
		if box.points then
			editor.commitBox(box)
		elseif isElement(box.element) then
			Group.toggle(box.element)
		end
		return
	end
	if press.dragged then
		local dragged = press.dragged
		press = nil
		if editor.submode == editor.MOUSE_SUBMODE and editor.selectedElement == dragged then dropElement(true, true) end
		return
	end
	if press.element == clickedElement then lastClick = press end
	press = nil

	-- attach element
	if (clickedElement) then
		if editor.selectedElement and editor.submode == editor.MOUSE_SUBMODE then
			dropElement(true, true)
			return
		end

		if Group.active and Group.contains(edf.edfGetAncestor(clickedElement)) then
			return Group.pick(clickedElement, key == "select_target_mouse" and editor.MOUSE_SUBMODE or editor.KEYBOARD_SUBMODE)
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
			if (key == "select_target_mouse") then
				dropElement(true,true)
			elseif (key == "select_target_keyboard") then
				if Group.active then return Group.pick(editor.selectedElement, editor.KEYBOARD_SUBMODE) end
				local reselect = editor.selectedElement
				selectElement(reselect, editor.KEYBOARD_SUBMODE, false, true, true)
			end
		else
			dropElement(true,true)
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

-- Cursor coordinates are pixels. Freecam uses the camera's world-space target.
function editor.updateDrag(x, y, z)
	if not press or editor.suspended then return end
	if editor.box then
		if press.points or (x - press.x)^2 + (y - press.y)^2 > CURSOR_DRAG_PIXELS^2 then
			editor.updateBox(x, y)
		end
		return
	end
	if press.dragged or not press.element then return end
	if getTickCount() - press.tick < DRAG_MINIMUM_CLICK_TIME then return end
	local camera = editor.mode == editor.CAMERA_MODE
	if camera and editor.selectedElement then return end
	if not camera and editor_gui.guiGetMouseOverElement() then return end
	local threshold = camera and CAMERA_DRAG_DISTANCE or CURSOR_DRAG_PIXELS
	local dz = camera and (z - press.z) or 0
	if (x - press.x)^2 + (y - press.y)^2 + dz^2 <= threshold^2 then return end
	local element = press.element
	if not isElement(element) or isElementLocked(edf.edfGetAncestor(element)) then
		editor.cancelClick()
		return
	end
	local pick = Group.active and Group.contains(edf.edfGetAncestor(element)) and Group.pick or selectElement
	if pick(element, editor.MOUSE_SUBMODE) and press then
		press.dragged = editor.selectedElement
	else
		editor.cancelClick()
	end
end

function processCursorMove(_, _, x, y)
	if editor.mode == editor.CURSOR_MODE then editor.updateDrag(x, y) end
end

-- selects element mouse is pointing to, or drops selected element (cursor mode)
function processCursorClick(button, keyState,cursorX, cursorY, worldX, worldY, worldZ, clickedElement)
	local clickedGUI
	if editor_gui then
		clickedGUI = editor_gui.guiGetMouseOverElement()
	end

	if editor.polygonDraft then
		if not clickedGUI and not editor.suspended and g_enableWorld and keyState == "down" then
			editor.polygonClick(button, cursorX, cursorY)
		end
		return
	end

	local key = getControlFromMouseKey(mouseButtonToKeyName(button))
	if ( clickedGUI ) or editor.suspended or not g_enableWorld or not key then
		if button == "left" then
			editor.cancelAreaResize()
			editor.cancelShapeResize()
		end
		if key and (keyState == "down" or (press and press.key == key)) then editor.cancelClick() end
		maybeCancelWorldBuildingMode(keyState)
		return
	end

	if button == "left" and (editor.resizeShape(keyState, cursorX, cursorY)
		or editor.resizeArea(keyState, cursorX, cursorY)) then return end
	local targetElement, targetX, targetY, targetZ = getTargetedElement(worldX, worldY, worldZ)
	if targetElement then
		clickedElement = targetElement
	elseif clickedElement then
		if getElementType(clickedElement) == "player" or isColPatchObject(clickedElement) then
			clickedElement = nil
		end
		targetX, targetY, targetZ = worldX, worldY, worldZ
	end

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
	if not mouseKey then return end
	if mouseKey == editor.boundKey("select_target_keyboard") then return "select_target_keyboard"
	elseif mouseKey == editor.boundKey("select_target_mouse") then return "select_target_mouse"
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
	controlHandler("cancel_group", "down", Group.cancel)
	controlHandler("toggle_group_pivot", "down", Group.togglePivot)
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
	if not bool then editor.cancelClick() end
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
