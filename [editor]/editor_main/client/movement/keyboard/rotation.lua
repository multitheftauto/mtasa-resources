local keyboard = Movement.keyboard

function keyboard.readRotation(state)
	local element = state.element
	local kind = getElementType(element)
	if kind == "editorEffect" or kind == "editorLight" or kind == "editorSearchLight" or exports.edf:isRotatableMarker(element) then
		state.rx, state.ry, state.rz = exports.edf:edfGetElementRotation(element)
	elseif kind == "player" or kind == "ped" then
		state.rx, state.ry, state.rz = getElementRotation(element, "default", true)
	elseif kind == "object" or kind == "building" or kind == "vehicle" then
		state.rx, state.ry, state.rz = getElementRotation(element, "ZYX")
	end
end

local function setHeading(element, heading)
	if exports.editor_gui:sx_getOptionData("enablePrecisionRotation") then
		local step = tonumber(exports.editor_gui:sx_getOptionData("precisionRotLevel"))
		heading = Movement.snap(heading, step)
	end
	local kind = getElementType(element)
	if kind == "editorEffect" or kind == "editorLight" or kind == "editorSearchLight" or exports.edf:isRotatableMarker(element) then
		clearElementQuat(element)
		return exports.edf:edfSetElementRotation(element, 0, 0, heading, false)
	end
	return setElementRotation(element, 0, 0, heading)
end

-- Attached peds do not inherit their parent's rotation.
local function rotatePeds(element, heading)
	for _, child in ipairs(getAttachedElements(element)) do
		if getElementType(child) == "ped" then setHeading(child, heading) end
	end
end

local function pressed(state, command, precision)
	local down = getCommandState(command)
	if not precision then return down end
	local previous = state.pressed[command]
	state.pressed[command] = down
	return down and not previous
end

local function rotateAxis(state, axis, positive, negative, speed, world)
	if not positive and not negative then return end
	local angle = positive and speed or -speed
	if Group.active then return Group.rotate(state, axis, angle, world) end
	state.rx, state.ry, state.rz = applyIncrementalRotation(state.element, axis, angle, world)
end

function keyboard.rotate(state, kind, world)
	if not state.rx and not Group.active then return end
	local speed, precision = Movement.rotationSpeed()
	local right = pressed(state, "element_move_right", precision)
	local left = pressed(state, "element_move_left", precision)
	if not Group.active and (kind == "ped" or kind == "player") then
		local heading = (state.rz - (right and speed or 0) + (left and speed or 0)) % 360
		if heading ~= state.rz and kind == "ped" then setHeading(state.element, -heading % 360) end
		state.rz = heading
		return
	end

	local x, y, z = state.rx, state.ry, state.rz
	rotateAxis(state, "yaw", right, left, speed, world)
	rotateAxis(state, "pitch", pressed(state, "element_move_upwards", precision),
		pressed(state, "element_move_downwards", precision), speed, world)
	rotateAxis(state, "roll", pressed(state, "element_move_forward", precision),
		pressed(state, "element_move_backward", precision), speed, world)
	if x ~= state.rx or y ~= state.ry or z ~= state.rz then
		rotatePeds(state.element, -state.rz % 360)
	end
end

function keyboard.resetRotation(state, kind)
	if Group.active then return Group.reset(state) end
	if not state.rx then return end
	if kind == "ped" then
		state.rz = 0
		setHeading(state.element, 0)
	elseif kind == "vehicle" or kind == "object" or kind == "building" or kind == "editorEffect" or kind == "editorLight" or kind == "editorSearchLight" or exports.edf:isRotatableMarker(state.element) then
		clearElementQuat(state.element)
		setHeading(state.element, state.rz)
		state.rx, state.ry = 0, 0
		rotatePeds(state.element, -state.rz % 360)
	end
end

function keyboard.rotateWheel(state, key)
	local speed = Movement.rotationSpeed()
	if key == "quick_rotate_decrease" then speed = -speed end
	if Group.active then return Group.rotate(state, "yaw", speed, not getCommandState("mod_rotate_local")) end
	keyboard.readRotation(state)
	local element = state.element
	local kind = getElementType(element)
	if kind == "vehicle" or kind == "object" or kind == "building" or kind == "editorEffect" or kind == "editorLight" or kind == "editorSearchLight" or exports.edf:isRotatableMarker(element) then
		local world = not getCommandState("mod_rotate_local")
		state.rx, state.ry, state.rz = applyIncrementalRotation(element, "yaw", speed, world)
		rotatePeds(element, -state.rz)
	elseif kind == "ped" then
		state.rz = (state.rz + speed) % 360
		setHeading(element, -state.rz)
	end
end
