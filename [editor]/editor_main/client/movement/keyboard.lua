local keyboard = Movement.keyboard

-- implement bounding box checking
local lastKeyStates = {}

local ignoreAllSurfaces = true
local moveSpeed = {slow = .025, medium = .25, fast = 2} -- meters per frame
local scalingSpeed = {slow = .01, medium = .1, fast = 1}

local isEnabled = false

local selectedElement

local posX, posY, posZ
local rotX, rotY, rotZ
local scale
local size

local collisionless
local lockToAxes = false
local centerToBaseDistance

local movementType
local MOVEMENT_MOVE = 1
local MOVEMENT_ROTATE_WORLD = 2
local MOVEMENT_ROTATE_LOCAL = 3

local localMoveSpace = false

local hasRotation = {
	object = true,
	player = true,
	vehicle = true,
	ped = true,
}

-- PRIVATE

local function getPositionFromElementOffset(element,offX,offY,offZ)
    local m = getElementMatrix ( element )
    local x = offX * m[1][1] + offY * m[2][1] + offZ * m[3][1] + m[4][1]
    local y = offX * m[1][2] + offY * m[2][2] + offZ * m[3][2] + m[4][2]
    local z = offX * m[1][3] + offY * m[2][3] + offZ * m[3][3] + m[4][3]
    return x, y, z
end

local function getCameraRotation ()
	local px, py, pz, lx, ly, lz = getCameraMatrix()
	local rotz = 6.2831853071796 - math.atan2 ( ( lx - px ), ( ly - py ) ) % 6.2831853071796
	local rotx = math.atan2 ( lz - pz, getDistanceBetweenPoints2D ( lx, ly, px, py ) )
	--Convert to degrees
	rotx = math.deg(rotx)
	rotz = -math.deg(rotz)

	return rotx, 180, rotz
end

local function roundRotation ( rot )
	if rot < 45 then
		return -rot
	else return (90 - rot) end
end

local function getMovementRotation(element)
	if exports.edf:isRotatableMarker(element) then
		return exports.edf:edfGetElementRotation(element)
	end
	local elementType = getElementType(element)
	if elementType == "player" or elementType == "ped" then
		return getElementRotation(element, "default", true)
	elseif elementType == "object" or elementType == "vehicle" then
		return getElementRotation(element, "ZYX")
	end
end

local function setSnappedRotation(element, x, y, z)
	if exports.editor_gui:sx_getOptionData("enablePrecisionRotation") then
		local step = tonumber(exports.editor_gui:sx_getOptionData("precisionRotLevel"))
		x, y, z = Movement.snap(x, step), Movement.snap(y, step), Movement.snap(z, step)
	end
	if exports.edf:isRotatableMarker(element) then
		clearElementQuat(element)
		return exports.edf:edfSetElementRotation(element, x, y, z)
	end
	return setElementRotation(element, x, y, z)
end

local function getCoordsWithBoundingBox(origX, origY, origZ)
	-- leave for now..
	local newX, newY, newZ = origX, origY, origZ
	return newX, newY, newZ
end

local function wasControlPressed(cmd)
	if getCommandState(cmd) == lastKeyStates[cmd] then
		return false
	end
	return getCommandState(cmd)
end

local function onClientRender_keyboard()
	if isMTAWindowActive() then
		return
	end
	if (selectedElement) then
		if (not isElement(selectedElement)) then
			selectedElement = nil
			return
		end
		if (getElementType(selectedElement) == "vehicle" and getVehicleType(selectedElement) == "Train") then
			setTrainDerailed(selectedElement, true)
		end
		if not (getCommandState("mod_rotate")) and not (getCommandState("mod_rotate_local")) then -- set position
			if movementType ~= MOVEMENT_MOVE then
				setMovementType("move")
				movementType = MOVEMENT_MOVE
			end

			local tempX, tempY, tempZ = posX, posY, posZ
			local camRotX, camRotY, camRotZ = getCameraRotation()
			camRotZ = camRotZ%360
			if ( lockToAxes ) then
				local remainder = math.mod ( camRotZ, 90 )
				camRotZ = camRotZ + roundRotation ( remainder )
			end

			local speed = Movement.getSpeed(moveSpeed)

			if not localMoveSpace then
				-- convert getCameraRotation output to radians
				camRotZ = math.rad(camRotZ)
				local distanceX = speed * math.cos(camRotZ)
				local distanceY = speed * math.sin(camRotZ)

				-- right/left
				if (getCommandState("element_move_right")) then
					tempX = tempX + distanceX
					tempY = tempY - distanceY
				end
				if (getCommandState("element_move_left")) then
					tempX = tempX - distanceX
					tempY = tempY + distanceY
				end

				-- forward/back
				if (getCommandState("element_move_forward")) then
					tempX = tempX + distanceY
					tempY = tempY + distanceX
				end

				if (getCommandState("element_move_backward")) then
					tempX = tempX - distanceY
					tempY = tempY - distanceX
				end

				-- up/down
				if (getCommandState("element_move_upwards")) then
					tempZ = tempZ + speed
				end
				if (getCommandState("element_move_downwards")) then
					tempZ = tempZ - speed
				end
			else
				-- local space
				local x, y, z = 0, 0, 0
				if getCommandState("element_move_right")     then x = x + speed end
				if getCommandState("element_move_left")      then x = x - speed end
				if getCommandState("element_move_forward")   then y = y + speed end
				if getCommandState("element_move_backward")  then y = y - speed end
				if getCommandState("element_move_upwards")   then z = z + speed end
				if getCommandState("element_move_downwards") then z = z - speed end

				if x ~= 0 or y ~= 0 or z ~= 0 then
					tempX, tempY, tempZ = getPositionFromElementOffset(selectedElement, x, y, z)
				end
			end

			-- check if position changed
			if (not (tempX == posX and tempY == posY and tempZ == posZ)) then
				if (ignoreAllSurfaces) then
					posX, posY, posZ = tempX, tempY, tempZ
				else
					-- get new coords with offsets from element's bounding box
					posX, posY, posZ = getCoordsWithBoundingBox(tempX, tempY, tempZ)
				end
				Movement.setPosition(selectedElement, posX, posY, posZ)
			end

		elseif (not getCommandState("reset_rotation")) then -- set rotation
			local exactsnap = exports["editor_gui"]:sx_getOptionData("enablePrecisionRotation")
			local snaplevel = tonumber(exports["editor_gui"]:sx_getOptionData("precisionRotLevel"))
			if exactsnap then -- if we want a exact rotation lets fix keyboard...
				local world_space = not getCommandState("mod_rotate_local")
				if world_space and movementType ~= MOVEMENT_ROTATE_WORLD then
					setMovementType("rotate_world")
					movementType = MOVEMENT_ROTATE_WORLD
				elseif not world_space and movementType ~= MOVEMENT_ROTATE_LOCAL then
					setMovementType("rotate_local")
					movementType = MOVEMENT_ROTATE_LOCAL
				end

				local speed = snaplevel

				if (getElementType(selectedElement) == "ped") or getElementType(selectedElement) == "player" then
					local tempRot = rotZ

					-- right/left
					if (wasControlPressed("element_move_right")) then
						tempRot = tempRot - speed
					end
					if (wasControlPressed("element_move_left")) then
						tempRot = tempRot + speed
					end
					tempRot = tempRot % 360

					-- check if rotation changed
					if (tempRot ~= rotZ) then
						if (getElementType(selectedElement) == "ped") then
							setSnappedRotation(selectedElement, 0,0,-tempRot%360)
						end
					end
					rotZ = tempRot
				else
					local tempRotX, tempRotY, tempRotZ = rotX, rotY, rotZ
					if (not tempRotX) then return false end

					local yaw, pitch, roll = 0, 0, 0

					-- yaw
					if (wasControlPressed("element_move_right")) then
						yaw = speed
					elseif (wasControlPressed("element_move_left")) then
						yaw = -speed
					end

					-- pitch
					if (wasControlPressed("element_move_upwards")) then
						pitch = speed
					elseif (wasControlPressed("element_move_downwards")) then
						pitch = -speed
					end

					-- roll
					if (wasControlPressed("element_move_forward")) then
						roll = speed
					elseif (wasControlPressed("element_move_backward")) then
						roll = -speed
					end

					-- Perform rotation about one axis at a time
					if yaw ~= 0 then
						tempRotX, tempRotY, tempRotZ = applyIncrementalRotation(selectedElement, "yaw", yaw, world_space)
					end
					if pitch ~= 0 then
						tempRotX, tempRotY, tempRotZ = applyIncrementalRotation(selectedElement, "pitch", pitch, world_space)
					end
					if roll ~= 0 then
						tempRotX, tempRotY, tempRotZ = applyIncrementalRotation(selectedElement, "roll", roll, world_space)
					end

					-- check if rotation changed
					if (not (tempRotX == rotX and tempRotY == rotY and tempRotZ == rotZ)) then
						--Peds don't have their rotation updated with their attached parents
						for i,element in ipairs(getAttachedElements(selectedElement)) do
							if getElementType(element) == "ped" then
								setSnappedRotation(element, 0,0,-tempRotZ%360)
							end
						end
						rotX, rotY, rotZ = tempRotX, tempRotY, tempRotZ
					end
				end
				lastKeyStates["element_move_right"] = getCommandState("element_move_right")
				lastKeyStates["element_move_left"] = getCommandState("element_move_left")
				lastKeyStates["element_move_forward"] = getCommandState("element_move_forward")
				lastKeyStates["element_move_backward"] = getCommandState("element_move_backward")
				lastKeyStates["element_move_upwards"] = getCommandState("element_move_upwards")
				lastKeyStates["element_move_downwards"] = getCommandState("element_move_downwards")
			else
				local bind
				local world_space = not getCommandState("mod_rotate_local")
				if world_space and movementType ~= MOVEMENT_ROTATE_WORLD then
					setMovementType("rotate_world")
					movementType = MOVEMENT_ROTATE_WORLD
				elseif not world_space and movementType ~= MOVEMENT_ROTATE_LOCAL then
					setMovementType("rotate_local")
					movementType = MOVEMENT_ROTATE_LOCAL
				end

				local speed = Movement.getSpeed(Movement.rotateSpeed)

				if (getElementType(selectedElement) == "ped") or getElementType(selectedElement) == "player" then
					local tempRot = rotZ

					-- right/left
					if (getCommandState("element_move_right")) then
						tempRot = tempRot - speed
					end
					if (getCommandState("element_move_left")) then
							tempRot = tempRot + speed
					end
					tempRot = tempRot % 360

					-- check if rotation changed
					if (tempRot ~= rotZ) then
						if (getElementType(selectedElement) == "ped") then
							setSnappedRotation(selectedElement, 0,0,-tempRot%360)
						end
					end
					rotZ = tempRot

				else
					local tempRotX, tempRotY, tempRotZ = rotX, rotY, rotZ
					if (not tempRotX) then return false end

					local yaw, pitch, roll = 0, 0, 0

					-- yaw
					if (wasControlPressed("element_move_right")) then
						yaw = speed
					elseif (wasControlPressed("element_move_left")) then
						yaw = -speed
					end

					-- pitch
					if (wasControlPressed("element_move_upwards")) then
						pitch = speed
					elseif (wasControlPressed("element_move_downwards")) then
						pitch = -speed
					end

					-- roll
					if (wasControlPressed("element_move_forward")) then
						roll = speed
					elseif (wasControlPressed("element_move_backward")) then
						roll = -speed
					end

					-- Perform rotation about one axis at a time
					if yaw ~= 0 then
						tempRotX, tempRotY, tempRotZ = applyIncrementalRotation(selectedElement, "yaw", yaw, world_space)
					end
					if pitch ~= 0 then
						tempRotX, tempRotY, tempRotZ = applyIncrementalRotation(selectedElement, "pitch", pitch, world_space)
					end
					if roll ~= 0 then
						tempRotX, tempRotY, tempRotZ = applyIncrementalRotation(selectedElement, "roll", roll, world_space)
					end

					-- check if rotation changed
					if (not (tempRotX == rotX and tempRotY == rotY and tempRotZ == rotZ)) then
						--Peds don't have their rotation updated with their attached parents
						for i,element in ipairs(getAttachedElements(selectedElement)) do
							if getElementType(element) == "ped" then
								setSnappedRotation(element, 0,0,-tempRotZ%360)
							end
						end
						rotX, rotY, rotZ = tempRotX, tempRotY, tempRotZ
					end
				end
			end
		else -- reset rotation
			if (rotX and rotY and rotZ) then
				if getCommandState("mod_rotate") then
					if (getElementType(selectedElement) == "vehicle") or (getElementType(selectedElement) == "object") or exports.edf:isRotatableMarker(selectedElement) then
						clearElementQuat(selectedElement)
						setSnappedRotation(selectedElement, 0, 0, rotZ)
						rotX, rotY = 0, 0
						for i,element in ipairs(getAttachedElements(selectedElement)) do
							if getElementType(element) == "ped" then
								setSnappedRotation(element, 0,0,-rotZ%360)
							end
						end
					elseif (getElementType(selectedElement) == "ped") then
						rotZ = 0
						setSnappedRotation(selectedElement, 0, 0, 0)
					end
				end
			end
		end

		-- Scale up/down for objects, markers
		local speed = Movement.getSpeed(scalingSpeed)

		if getElementType(selectedElement) == "object" then
			scale = getObjectScale(selectedElement)
			local tempScale = scale
			local snaplevel = tonumber(exports["editor_gui"]:sx_getOptionData("elemScalingSnap"))
			if getCommandState("element_scale_up") then
				tempScale = scale + speed
				tempScale = Movement.snap(tempScale, snaplevel)
			elseif getCommandState("element_scale_down") then
				tempScale = scale - speed
				tempScale = Movement.snap(tempScale, snaplevel)
			end
			if tempScale ~= scale then
				setObjectScale(selectedElement, tempScale)
				scale = tempScale
			end
        elseif getElementType(selectedElement) == "marker" then
			size = getMarkerSize(selectedElement)
			local tempSize = size
			local snaplevel = tonumber(exports["editor_gui"]:sx_getOptionData("elemScalingSnap"))
			if getCommandState("element_scale_up") then
				tempSize = size + speed
				tempSize = Movement.snap(tempSize, snaplevel)
			elseif getCommandState("element_scale_down") then
				tempSize = size - speed
				tempSize = Movement.snap(tempSize, snaplevel)
			end
			if tempSize ~= size then
				setMarkerSize(selectedElement, tempSize)
				size = tempSize
			end
		end
	end
end

local function rotateWithMouseWheel(key, keyState)
	if (isCursorShowing() and exports.editor_gui:guiGetMouseOverElement()) then
		return
	end
	local world_space = not getCommandState("mod_rotate_local")
	local speed = Movement.getSpeed(Movement.rotateSpeed)

	if (key == "quick_rotate_decrease") then
		speed = speed * -1
	end

	rotX, rotY, rotZ = getMovementRotation(selectedElement)
	if (getElementType(selectedElement) == "vehicle" or getElementType(selectedElement) == "object") or exports.edf:isRotatableMarker(selectedElement) then
		rotX, rotY, rotZ = applyIncrementalRotation(selectedElement, "yaw", speed, world_space)
		--Peds don't have their rotation updated with their attached parents
		for i,element in ipairs(getAttachedElements(selectedElement)) do
			if getElementType(element) == "ped" then
				setSnappedRotation(element, 0,0,-rotZ)
			end
		end
	elseif (getElementType(selectedElement) == "ped") then
		rotZ = rotZ + speed
		rotZ = rotZ % 360
		setSnappedRotation(selectedElement, 0,0,-rotZ)
	end
end

-- PUBLIC

function keyboard.attachElement(element)
	if (not selectedElement) then
		selectedElement = element
		posX, posY, posZ = getElementPosition(element)
		movementType = MOVEMENT_MOVE

		-- Clear the quat rotation when attaching to element
		clearElementQuat(selectedElement)

		if (getElementType(element) == "vehicle") or (getElementType(element) == "object") or exports.edf:isRotatableMarker(element) then
			rotX, rotY, rotZ = getMovementRotation(element)
		elseif (getElementType(element) == "player") or (getElementType(element) == "ped") then
			rotX, rotY, rotZ = getMovementRotation(element)
		end
		keyboard.enable()
		return true
	else
		return false
	end
end

function keyboard.detachElement()
	if (selectedElement) then
		keyboard.disable()

		-- Clear the quat rotation when detaching from element
		clearElementQuat(selectedElement)

		-- fix for local elements
		if not isElementLocal(selectedElement) then
			-- sync position/rotation
			posX, posY, posZ = getElementPosition(selectedElement)
			triggerServerEvent("syncProperty", localPlayer, "position", {posX, posY, posZ}, exports.edf:edfGetAncestor(selectedElement))
			if exports.edf:isRotatableMarker(selectedElement) then
				triggerServerEvent("syncProperty", localPlayer, "target", getElementData(selectedElement, "target") or "", exports.edf:edfGetAncestor(selectedElement))
			elseif hasRotation[getElementType(selectedElement)] then
				rotX, rotY, rotZ = getMovementRotation(selectedElement)
				triggerServerEvent("syncProperty", localPlayer, "rotation", {rotX, rotY, rotZ}, exports.edf:edfGetAncestor(selectedElement))
			end
			if getElementType(selectedElement) == "object" then
				scale = getObjectScale(selectedElement)
				triggerServerEvent("syncProperty", localPlayer, "scale", scale, exports.edf:edfGetAncestor(selectedElement))
			end
			if getElementType(selectedElement) == "marker" then
				size = getMarkerSize(selectedElement)
				triggerServerEvent("syncProperty", localPlayer, "size", size, exports.edf:edfGetAncestor(selectedElement))
			end
		end
		selectedElement = nil
		posX, posY, posZ = nil, nil, nil
		rotX, rotY, rotZ = nil, nil, nil
		scale = nil
		return true
	else
		return false
	end
end

function keyboard.setMoveSpeeds(slow, medium, fast)
	moveSpeed.slow = slow
	moveSpeed.medium = medium
	moveSpeed.fast = fast
end

function keyboard.setScalingSpeeds(slow, medium, fast)
	scalingSpeed.slow = slow
	scalingSpeed.medium = medium
	scalingSpeed.fast = fast
end

function keyboard.toggleAxesLock ( bool )
	lockToAxes = bool
	return true
end

function keyboard.toggleLocalMoveSpace()
	localMoveSpace = not localMoveSpace
	exports.editor_gui:outputMessage("Local Move Space Mode "..(localMoveSpace and "Enabled" or "Disabled"), 50, 255, 50)
end

function keyboard.enable()
	if isEnabled then
		return false
	end
	bindControl("quick_rotate_increase", "down", rotateWithMouseWheel) --rotate left
	bindControl("quick_rotate_decrease", "down", rotateWithMouseWheel) --rotate right
	addEventHandler("onClientRender", root, onClientRender_keyboard)
	isEnabled = true
end

function keyboard.disable()
	if (not isEnabled) then
		return false
	end
	unbindControl("quick_rotate_increase", "down", rotateWithMouseWheel) --rotate left
	unbindControl("quick_rotate_decrease", "down", rotateWithMouseWheel) --rotate right
	removeEventHandler("onClientRender", root, onClientRender_keyboard)
	isEnabled = false
end
