local keyboard = Movement.keyboard

local state
local enabled = false

local function setMode(mode)
	if state.mode == mode then return end
	state.mode = mode
	if mode == "move" then state.pressed = {} end
	setMovementType(mode)
end

local function render()
	if EditorState.box or not state or isMTAWindowActive() or not isMTAWindowFocused() then return end
	local element = state.element
	if not isElement(element) then
		keyboard.detachElement()
		return
	end
	local kind = getElementType(element)
	if kind == "vehicle" and getVehicleType(element) == "Train" then
		setTrainDerailed(element, true)
	end

	local world = getCommandState("mod_rotate")
	local relative = getCommandState("mod_rotate_local")
	if not world and not relative then
		setMode("move")
		keyboard.translate(state)
	elseif getCommandState("reset_rotation") then
		if world then keyboard.resetRotation(state, kind) end
	else
		setMode(relative and "rotate_local" or "rotate_world")
		keyboard.rotate(state, kind, not relative)
	end
	if not Group.active then keyboard.scale(state, kind) end
end

local function rotateWithMouseWheel(key)
	if EditorState.box or not state or not isElement(state.element) then return end
	if isCursorShowing() and exports.editor_gui:guiGetMouseOverElement() then return end
	keyboard.rotateWheel(state, key)
end

function keyboard.attachElement(element)
	if state then return false end
	state = {element = element, mode = "move"}
	keyboard.enable()
	return true
end

function keyboard.detachElement()
	if not state then return false end
	keyboard.disable()
	clearElementQuat(state.element)
	state = nil
	return true
end

function keyboard.enable()
	if enabled or not state or not isElement(state.element) then return false end
	-- Properties may have changed while the movement handlers were suspended.
	state.x, state.y, state.z = getElementPosition(state.element)
	state.pressed, state.scale = {}, nil
	clearElementQuat(state.element)
	keyboard.readRotation(state)
	bindControl("quick_rotate_increase", "down", rotateWithMouseWheel)
	bindControl("quick_rotate_decrease", "down", rotateWithMouseWheel)
	addEventHandler("onClientRender", root, render)
	enabled = true
end

function keyboard.disable()
	if not enabled then return false end
	unbindControl("quick_rotate_increase", "down", rotateWithMouseWheel)
	unbindControl("quick_rotate_decrease", "down", rotateWithMouseWheel)
	removeEventHandler("onClientRender", root, render)
	enabled = false
end
