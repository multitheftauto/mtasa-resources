local keyboard = Movement.keyboard

local speeds = {slow = 0.025, medium = 0.25, fast = 2}
local lockToAxes = false
local localSpace = false

function keyboard.setMoveSpeeds(slow, medium, fast)
	speeds.slow, speeds.medium, speeds.fast = slow, medium, fast
end

function keyboard.toggleAxesLock(enabled)
	lockToAxes = enabled
	return true
end

function keyboard.toggleLocalMoveSpace()
	localSpace = not localSpace
	exports.editor_gui:outputMessage("Local Move Space Mode " .. (localSpace and "Enabled" or "Disabled"), 50, 255, 50)
end

local function localPosition(state, x, y, z)
	local m = getElementMatrix(state.element)
	if not m then return state.x, state.y, state.z end
	return x * m[1][1] + y * m[2][1] + z * m[3][1] + state.x,
		x * m[1][2] + y * m[2][2] + z * m[3][2] + state.y,
		x * m[1][3] + y * m[2][3] + z * m[3][3] + state.z
end

-- Preserve the editor's heading conversion at 45-degree axis-lock boundaries.
local fullTurn = 6.2831853071796

local function cameraPosition(state, x, y, z)
	local px, py, _, lx, ly = getCameraMatrix()
	local heading = -math.deg(fullTurn - math.atan2(lx - px, ly - py) % fullTurn) % 360
	if lockToAxes then
		local remainder = heading % 90
		heading = heading + (remainder < 45 and -remainder or 90 - remainder)
	end
	local radians = math.rad(heading)
	local cos, sin = math.cos(radians), math.sin(radians)
	return state.x + x * cos + y * sin, state.y - x * sin + y * cos, state.z + z
end

local function axis(positive, negative)
	return (getCommandState(positive) and 1 or 0) - (getCommandState(negative) and 1 or 0)
end

function keyboard.translate(state)
	local x = axis("element_move_right", "element_move_left")
	local y = axis("element_move_forward", "element_move_backward")
	local z = axis("element_move_upwards", "element_move_downwards")
	if x == 0 and y == 0 and z == 0 then return end

	local vertical = z ~= 0
	local speed = Movement.getSpeed(speeds)
	x, y, z = x * speed, y * speed, z * speed
	local kind = localSpace and getElementType(state.element)
	if kind and kind ~= "editorColPolygon" and kind ~= "water" and kind ~= "editorEffect" and kind ~= "editorLight" and kind ~= "editorSearchLight" and kind ~= "editorSound" then
		x, y, z = localPosition(state, x, y, z)
	else
		x, y, z = cameraPosition(state, x, y, z)
	end
	if x == state.x and y == state.y and z == state.z then return end
	-- Accumulate unsnapped coordinates so small steps can cross the snap threshold.
	state.x, state.y, state.z = x, y, z
	Movement.setPosition(state.element, x, y, z, vertical)
end
