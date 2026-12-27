local preview = GUIState.browser.preview

---Created by norby89, based upon freecam by eAi
-- state variables
local rotX, rotY = 0, 0
local cameraDistance = 0
local isEnabled = false
--couldn't figure out a "this event is already handled" bug so events are always handed until browser is turned off
local isHandled1, isHandled2
-- local tx, ty, tz = 0, 0, 0

-- configurable parameters
GUIState.browser.look = {
	mouseSensitivity = 1,
	maxYAngle = 188, -- 188.4955575 (90 degrees)
	camZOffset = 0, -- increase if the cam is too low

	invertedX = -1, -- invertedX should be left unchanged
	invertedY = -1,

	distance = 4,
	minDistance = 2,
	maxDistance = 40,
	scrollUnits = 5,
	scrollSpeed = 0.1,
	up = "mouse_wheel_up",
	down = "mouse_wheel_down",

	target = localPlayer
}

function elementLookFrame ()
	if not GUIState.browser.look.target then return end
	if not isHandled1 then return end
	if not isElementLookEnabled() then return end
	if ( cameraDistance ~= GUIState.browser.look.distance ) then
		resetCamDist()
	end

	-- work out an angle in radians based on the number of pixels the cursor has moved (ever)
	local camAngleX = GUIState.browser.look.invertedX * rotX / 120
	local camAngleY = GUIState.browser.look.invertedY * rotY / 120

	-- get the position of the target
	local camTargetX, camTargetY, camTargetZ = preview.x, preview.y, preview.z

	-- calculate a new positions for the camera
	local distX = math.cos ( camAngleY ) * cameraDistance
	local camPosX = camTargetX + ( ( math.cos ( camAngleX ) ) * distX )
	local camPosY = camTargetY + ( ( math.sin ( camAngleX ) ) * distX )
	local camPosZ = camTargetZ + math.sin ( camAngleY ) * cameraDistance

	-- set the new camera position and target
	setCameraMatrix ( camPosX, camPosY, camPosZ, camTargetX, camTargetY, camTargetZ )
end

function elementLookMouse ( cX, cY, aX, aY )
	if not isHandled2 then return end
	if not isElementLookEnabled() then return end
	if isMTAWindowActive() then return end
	--ignore mouse movement if the cursor is on
	if isCursorShowing() then return end

	local width, height = guiGetScreenSize()
	aX = aX - width / 2
	aY = aY - height / 2
	rotX = rotX + aX * GUIState.browser.look.mouseSensitivity
	rotY = rotY - aY * GUIState.browser.look.mouseSensitivity

	-- limit the camera to stop it going too far up or down
	if rotY < -GUIState.browser.look.maxYAngle then
		rotY = -GUIState.browser.look.maxYAngle
	elseif rotY > GUIState.browser.look.maxYAngle then
		rotY = GUIState.browser.look.maxYAngle
	end

	-- keep the angle within the 0, 360 range
	rotX = keepInRange ( toRad(360), rotX )
end

function resetCamDist()
	local multiplier = math.abs ( cameraDistance - GUIState.browser.look.distance )
	if multiplier < 0.1 then
		multiplier = 0
	end
	local newDistance = GUIState.browser.look.scrollSpeed * multiplier

	if cameraDistance < GUIState.browser.look.distance then
		if cameraDistance + newDistance < GUIState.browser.look.distance then
			cameraDistance = cameraDistance + newDistance
		end
	elseif cameraDistance - newDistance > GUIState.browser.look.distance then
		cameraDistance = cameraDistance - newDistance
	end
end

function keepInRange ( range, angle )
	if angle > range then
		while angle > range do
			angle = angle - range
		end
	elseif angle < 0 then
		while angle < 0 do
			angle = angle + range
		end
	end
	return angle
end

function toRad ( angle )
	return ( math.rad ( angle ) * 120 )
end

function toDeg ( angle )
	return ( math.deg ( angle / 120 ) )
end

function math.round ( value )
	return math.floor ( value + 0.5 )
end

function scrollDown()
	GUIState.browser.look.distance = GUIState.browser.look.distance + GUIState.browser.look.scrollUnits
end

function scrollUp()
	if GUIState.browser.look.distance - GUIState.browser.look.scrollUnits > GUIState.browser.look.minDistance
		then GUIState.browser.look.distance = GUIState.browser.look.distance - GUIState.browser.look.scrollUnits
		else GUIState.browser.look.distance = GUIState.browser.look.minDistance
	end
end

-- param:  dontChangeFixedMode  leaves toggleCameraFixedMode alone if true, enables it if false or nil (optional)
function enableElementLook (dontChangeFixedMode, target, newRotX, newRotY)
	if isElementLookEnabled() then
		return false
	end

	if target then
		GUIState.browser.look.target = target
	else GUIState.browser.look.target = localPlayer
	end

	--tx, ty, tz = getElementPosition ( browserElementLookOptions.target )
	cameraDistance = GUIState.browser.look.distance
	if ( newRotX and newRotY ) then
		rotX = toRad ( 360 + 90 - newRotX )
		rotY = toRad ( newRotY )
	end

	bindControl ( GUIState.browser.look.down, "down", scrollDown )
	bindControl ( GUIState.browser.look.up, "down", scrollUp )
	isEnabled = true
end


-- param:  dontChangeFixedMode  leaves toggleCameraFixedMode alone if true, disables it if false or nil (optional)
function disableElementLook(dontChangeFixedMode)
	unbindControl ( GUIState.browser.look.up, "down", scrollUp )
	unbindControl ( GUIState.browser.look.down, "down", scrollDown )
	isEnabled = false
end

function isElementLookEnabled()
	return isEnabled
end

function setFreelookEvents(bool)
	if bool then
		isHandled1 = addEventHandler("onClientRender", root, elementLookFrame)
		isHandled2 = addEventHandler("onClientCursorMove",root,elementLookMouse)
	else
		removeEventHandler("onClientRender", root, elementLookFrame)
		removeEventHandler("onClientCursorMove",root,elementLookMouse)
		isHandled1,isHandled2 = false,false
	end
end
