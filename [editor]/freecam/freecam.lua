-- state variables
local speed = 0
local strafespeed = 0
local rotX, rotY = 0,0
local velocityX, velocityY, velocityZ
local width, height = guiGetScreenSize()
local lastFrameTick
local baseFrameTime = 1000 / 60
local maxFrameFactor = 4

-- configurable parameters
local options = {
	invertMouseLook = false,
	normalMaxSpeed = 2,
	slowMaxSpeed = 0.2,
	fastMaxSpeed = 12,
	smoothMovement = true,
	acceleration = 0.3,
	decceleration = 0.15,
	mouseSensitivity = 0.3,
	maxYAngle = 188,
	key_fastMove = "lshift",
	key_slowMove = "lalt",
	key_forward = "forwards",
	key_backward = "backwards",
	key_left = "left",
	key_right = "right",
	key_forward_veh = "accelerate",
	key_backward_veh = "brake_reverse",
	key_left_veh = "vehicle_left",
	key_right_veh = "vehicle_right",
	fov = 70
}

local controlToKey = {
	["forwards"] = "w",
	["backwards"] = "s",
	["left"] = "a",
	["right"] = "d",
	["accelerate"] = "w",
	["brake_reverse"] = "s",
	["vehicle_left"] = "a",
	["vehicle_right"] = "d",
}

local mouseFrameDelay = 0

local function getFrameFactor()
	local now = getTickCount()
	local elapsed = now - lastFrameTick
	lastFrameTick = now
	return math.min(math.max(elapsed / baseFrameTime, 0), maxFrameFactor)
end

local function inputBlocked()
	return isMTAWindowActive() or not isMTAWindowFocused()
end

local rawKeys = {lshift = true, lalt = true, arrow_u = true, arrow_d = true, arrow_l = true, arrow_r = true}

local function active(key, dead)
	if rawKeys[key] then return getKeyState(key) end
	if dead then return getKeyState(controlToKey[key] or key) end
	return getPedControlState(key)
end

local function direction(key, vehicleKey, arrow, dead)
	if options.smoothMovement and getKeyState(arrow) then return 0 end
	return (active(key, dead) or active(vehicleKey, dead)) and 1 or 0
end

local function readMovement()
	if inputBlocked() then return 0, 0 end
	local dead = isPedDead(localPlayer)
	local speed = options.normalMaxSpeed
	if active(options.key_fastMove, dead) then
		speed = options.fastMaxSpeed
	elseif active(options.key_slowMove, dead) then
		speed = options.slowMaxSpeed
	end
	local forward = direction(options.key_forward, options.key_forward_veh, "arrow_u", dead)
		- direction(options.key_backward, options.key_backward_veh, "arrow_d", dead)
	local left = direction(options.key_left, options.key_left_veh, "arrow_l", dead)
		- direction(options.key_right, options.key_right_veh, "arrow_r", dead)
	return forward * speed, left * speed
end

-- Speeds are in units per 60 Hz frame. Integrate the easing curve over the
-- elapsed time so short and long frames cover the same total distance.
local function moveAxis(current, target, acceleration, frameFactor)
	if not options.smoothMovement then
		return target, target * frameFactor
	end

	local rate = target == 0 and options.decceleration or acceleration
	if rate <= 0 then
		return current, current * frameFactor
	end

	local nextSpeed = target + (current - target) * math.exp(-rate * frameFactor)
	local distance = target * frameFactor + (current - nextSpeed) / rate
	if math.abs(nextSpeed - target) < 0.0001 then
		nextSpeed = target
	end
	return nextSpeed, distance
end

local function freecamFrame()
	local frameFactor = getFrameFactor()
	local forward, left = readMovement()
	local forwardDistance, strafeDistance
	speed, forwardDistance = moveAxis(speed, forward, options.acceleration, frameFactor)
	strafespeed, strafeDistance = moveAxis(strafespeed, left, options.acceleration / 2, frameFactor)

	local sinX, cosX = math.sin(rotX), math.cos(rotX)
	local cosY = math.cos(rotY)
	local dirX, dirY, dirZ = cosY * sinX, cosY * cosX, math.sin(rotY)
	local x, y, z = getCameraMatrix()
	x = x + dirX * forwardDistance - cosX * strafeDistance
	y = y + dirY * forwardDistance + sinX * strafeDistance
	z = z + dirZ * forwardDistance

	-- Report velocity independently of the time spent rendering this frame.
	velocityX = dirX * speed - cosX * strafespeed
	velocityY = dirY * speed + sinX * strafespeed
	velocityZ = dirZ * speed

	setCameraMatrix(x, y, z, x + dirX * 100, y + dirY * 100, z + dirZ * 100, 0, options.fov)
end

local function wrapAngle(angle)
	if angle > math.pi then return angle - 2 * math.pi end
	if angle < -math.pi then return angle + 2 * math.pi end
	return angle
end

local function freecamMouse(_, _, x, y)
	-- Ignore residual cursor movement after switching back to the camera.
	if isCursorShowing() or inputBlocked() then
		mouseFrameDelay = 5
		return
	elseif mouseFrameDelay > 0 then
		mouseFrameDelay = mouseFrameDelay - 1
		return
	end

	local dx, dy = x - width / 2, y - height / 2
	if options.invertMouseLook then dy = -dy end
	rotX = wrapAngle(rotX + dx * options.mouseSensitivity * 0.01745)
	rotY = wrapAngle(rotY - dy * options.mouseSensitivity * 0.01745)
	-- Stay short of vertical so strafing retains a horizontal reference.
	local limit = math.pi / 2.05
	rotY = math.max(-limit, math.min(limit, rotY))
end

function getFreecamVelocity()
	return velocityX,velocityY,velocityZ
end

-- params: x, y, z  sets camera's position (optional)
function setFreecamEnabled (x, y, z)
	if isFreecamEnabled() then
		return false
	end

	if (x and y and z) then
	    setCameraMatrix ( x, y, z, nil, nil, nil, 0, options.fov )
	end
	lastFrameTick = getTickCount()
	addEventHandler("onClientRender", root, freecamFrame)
	addEventHandler("onClientCursorMove",root, freecamMouse)
	setElementData(localPlayer, "freecam:state", true)

	return true
end

function setFreecamDisabled()
	if not isFreecamEnabled() then
		return false
	end

	velocityX,velocityY,velocityZ = 0,0,0
	speed, strafespeed = 0, 0
	removeEventHandler("onClientRender", root, freecamFrame)
	removeEventHandler("onClientCursorMove",root, freecamMouse)
	setElementData(localPlayer, "freecam:state", false)

	return true
end

function isFreecamEnabled()
	return getElementData(localPlayer,"freecam:state")
end

function getFreecamOption(name)
	return options[name]
end

function setFreecamOption(name, value)
	if value == nil or options[name] == nil then return false end
	options[name] = value
	return true
end

addEvent("doSetFreecamEnabled", true)
addEventHandler("doSetFreecamEnabled", root, setFreecamEnabled)

addEvent("doSetFreecamDisabled", true)
addEventHandler("doSetFreecamDisabled", root, setFreecamDisabled)

addEvent("doSetFreecamOption", true)
addEventHandler("doSetFreecamOption", root, setFreecamOption)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if getElementData(localPlayer, "freecam:state") then
		setElementData(localPlayer, "freecam:state", false)
	end
end)