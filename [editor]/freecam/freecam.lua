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
    local currentTick = getTickCount()
    local frameFactor = math.max((currentTick - lastFrameTick) / baseFrameTime, 0)
    lastFrameTick = currentTick

    return math.min(frameFactor, maxFrameFactor)
end

local function isFreecamInputActive(key)
	if isMTAWindowActive() then
		return false
	end
	if not isMTAWindowFocused() then
		return false
	end
	if key == "lshift" or key == "lalt" or key == "arrow_u" or key == "arrow_d" or key == "arrow_l" or key == "arrow_r" then
		return getKeyState(key)
	end
	if isPedDead(localPlayer) then
		-- We must use getKeyState when dead we also have to hope they're using WASD
		return getKeyState(controlToKey[key])
	else
		-- We can use getControlState
		return getPedControlState(key)
	end
end

-- PRIVATE

local function getMoveInput(key, vehicleKey, arrow)
	if options.smoothMovement and isFreecamInputActive(arrow) then
		return 0
	end
	return (isFreecamInputActive(key) or isFreecamInputActive(vehicleKey)) and 1 or 0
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
	local maxSpeed = options.normalMaxSpeed
	if isFreecamInputActive(options.key_fastMove) then
		maxSpeed = options.fastMaxSpeed
	elseif isFreecamInputActive(options.key_slowMove) then
		maxSpeed = options.slowMaxSpeed
	end

	local forward = getMoveInput(options.key_forward, options.key_forward_veh, "arrow_u")
		- getMoveInput(options.key_backward, options.key_backward_veh, "arrow_d")
	local left = getMoveInput(options.key_left, options.key_left_veh, "arrow_l")
		- getMoveInput(options.key_right, options.key_right_veh, "arrow_r")

	local forwardDistance, strafeDistance
	speed, forwardDistance = moveAxis(speed, forward * maxSpeed, options.acceleration, frameFactor)
	strafespeed, strafeDistance = moveAxis(strafespeed, left * maxSpeed, options.acceleration / 2, frameFactor)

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

local function freecamMouse (cX,cY,aX,aY)
	--ignore mouse movement if the cursor or MTA window is on
	--and do not resume it until at least 5 frames after it is toggled off
	--(prevents cursor mousemove data from reaching this handler)
	if isCursorShowing() or isMTAWindowActive() or (not isMTAWindowFocused()) then
		mouseFrameDelay = 5
		return
	elseif mouseFrameDelay > 0 then
		mouseFrameDelay = mouseFrameDelay - 1
		return
	end

	-- how far have we moved the mouse from the screen center?
    aX = aX - width / 2
    aY = aY - height / 2

	--invert the mouse look if specified
	if options.invertMouseLook then
		aY = -aY
	end

    rotX = rotX + aX * options.mouseSensitivity * 0.01745
    rotY = rotY - aY * options.mouseSensitivity * 0.01745

	local PI = math.pi
	if rotX > PI then
		rotX = rotX - 2 * PI
	elseif rotX < -PI then
		rotX = rotX + 2 * PI
	end

	if rotY > PI then
		rotY = rotY - 2 * PI
	elseif rotY < -PI then
		rotY = rotY + 2 * PI
	end
    -- limit the camera to stop it going too far up or down - PI/2 is the limit, but we can't let it quite reach that or it will lock up
	-- and strafing will break entirely as the camera loses any concept of what is 'up'
    if rotY < -PI / 2.05 then
       rotY = -PI / 2.05
    elseif rotY > PI / 2.05 then
        rotY = PI / 2.05
    end
end

-- PUBLIC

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

-- param:  dontChangeFixedMode  leaves toggleCameraFixedMode alone if true, disables it if false or nil (optional)
function setFreecamDisabled()
	if not isFreecamEnabled() then
		return false
	end

	velocityX,velocityY,velocityZ = 0,0,0
	speed = 0
	strafespeed = 0
	removeEventHandler("onClientRender", root, freecamFrame)
	removeEventHandler("onClientCursorMove",root, freecamMouse)
	setElementData(localPlayer, "freecam:state", false)

	return true
end

function isFreecamEnabled()
	return getElementData(localPlayer,"freecam:state")
end

function getFreecamOption(theOption, value)
	return options[theOption]
end

function setFreecamOption(theOption, value)
	-- Don't allow value to be nil as that would delete the option
	if value == nil then
		return false
	end
	if options[theOption] ~= nil then
		options[theOption] = value
		return true
	else
		return false
	end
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