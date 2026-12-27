Movement = {
	cursor = {},
	freecam = {},
	keyboard = {},
	maxDistance = 100,
	zoomLimit = 150,
	rotateSpeed = {slow = 1, medium = 8, fast = 40},
}

function setMovementOptions(move, rotate, scale, lockToAxes)
	Movement.keyboard.setMoveSpeeds(unpack(move))
	Movement.keyboard.setScalingSpeeds(unpack(scale))
	Movement.keyboard.toggleAxesLock(lockToAxes)
	Movement.rotateSpeed.slow, Movement.rotateSpeed.medium, Movement.rotateSpeed.fast = unpack(rotate)
end

function Movement.getSpeed(speeds)
	if getCommandState("mod_slow_speed") then return speeds.slow end
	if getCommandState("mod_fast_speed") then return speeds.fast end
	return speeds.medium
end

local zoomSpeed = {slow = 0.5, medium = 2, fast = 6}

function Movement.zoom(key)
	if getCommandState("mod_rotate") then return false end

	local speed = Movement.getSpeed(zoomSpeed)
	if key == "zoom_in" then
		Movement.maxDistance = math.max(Movement.maxDistance - speed, 2)
	else
		Movement.maxDistance = math.min(Movement.maxDistance + speed, Movement.zoomLimit)
	end
	return true
end

function Movement.snap(value, step)
	if not step or step <= 0 then return value end
	return tonumber(("%.0f"):format(value / step)) * step
end

local function snapVector(x, y, z, option)
	local step = tonumber(exports.editor_gui:sx_getOptionData(option))
	return Movement.snap(x, step), Movement.snap(y, step), Movement.snap(z, step)
end

function Movement.setPosition(element, x, y, z)
	if not isElement(element) then return false end
	if exports.editor_gui:sx_getOptionData("enablePrecisionSnap") then
		x, y, z = snapVector(x, y, z, "precisionLevel")
	end
	if exports.edf:isRotatableMarker(element) then
		return exports.edf:edfSetElementPosition(element, x, y, z)
	end
	return setElementPosition(element, x, y, z)
end

function Movement.rotateWithMouse(element, key, rx, ry, rz)
	local speed = Movement.getSpeed(Movement.rotateSpeed)
	if key == "quick_rotate_decrease" then speed = -speed end

	local elementType = getElementType(element)
	if elementType == "vehicle" or elementType == "object" or exports.edf:isRotatableMarker(element) then
		rx, ry, rz = applyIncrementalRotation(element, "yaw", speed)
		-- Attached peds do not inherit their parent's rotation.
		for _, child in ipairs(getAttachedElements(element)) do
			if getElementType(child) == "ped" then
				setElementRotation(child, 0, 0, -rz, "default", true)
			end
		end
	elseif elementType == "ped" then
		rz = (rz + speed) % 360
		setElementRotation(element, 0, 0, -rz % 360, "default", true)
	end
	return rx, ry, rz
end

-- Track the physical handle, but send changes against its selected EDF owner.
local previous

local function snapshot(handle)
	if not isElement(handle) or isElementLocal(handle) then return {} end
	local kind = getElementType(handle)
	local state = {position = {getElementPosition(handle)}}
	if kind == "object" or kind == "vehicle" then
		state.rotation = {getElementRotation(handle, "ZYX")}
		if kind == "object" then state.scale = getObjectScale(handle) end
	elseif kind == "ped" or kind == "player" then
		state.rotation = {getElementRotation(handle, "default", true)}
	elseif kind == "marker" then
		state.size = getMarkerSize(handle)
		if exports.edf:isRotatableMarker(handle) then
			state.target = getElementData(handle, "target") or ""
		end
	end
	return state
end

function Movement.begin(handle)
	previous = snapshot(handle)
end

local function changed(value, old)
	if type(value) ~= "table" or type(old) ~= "table" then return value ~= old end
	return value[1] ~= old[1] or value[2] ~= old[2] or value[3] ~= old[3]
end

function Movement.sync(element, handle, dropping, releaseLock)
	if not isElement(element) or isElementLocal(element) then return end
	local current = snapshot(handle)
	local changes = {}
	for field, value in pairs(current) do
		if not previous or changed(value, previous[field]) then changes[field] = value end
	end

	if dropping then
		previous = nil
		-- Even an unchanged selection must finish its history entry and unlock.
		triggerServerEvent("onElementDrop", element, changes, releaseLock)
	elseif next(changes) then
		-- Changing camera modes keeps the same selection and undo entry.
		previous = current
		triggerServerEvent("syncMovement", element, changes)
	end
end
