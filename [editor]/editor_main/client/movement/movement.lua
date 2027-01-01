local defaultDistance = 100
Movement = {
	cursor = {},
	freecam = {},
	keyboard = {},
	maxDistance = defaultDistance,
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

function Movement.rotationSpeed()
	local precision = exports.editor_gui:sx_getOptionData("enablePrecisionRotation")
	if precision then return tonumber(exports.editor_gui:sx_getOptionData("precisionRotLevel")), true end
	return Movement.getSpeed(Movement.rotateSpeed), false
end

local zoomSpeed = {slow = 0.5, medium = 2, fast = 6}

function Movement.restorePlacementRange()
	Movement.maxDistance = math.max(Movement.maxDistance, defaultDistance)
end

function Movement.zoom(key)
	if getCommandState("mod_rotate") or getCommandState("mod_rotate_local") then return false end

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

-- Page Up/Down translates absolute bounds. Blank limits stay unlimited.
local limits = {"minZ", "maxZ"}
function Movement.shiftPolygon(element, dz)
	if dz == 0 then return end
	for _, key in ipairs(limits) do
		local value = tonumber(getElementData(element, key, false))
		if value then setElementData(element, key, tostring(value + dz), false) end
	end
end

function Movement.setPosition(element, x, y, z, vertical)
	if not isElement(element) then return false end
	if exports.editor_gui:sx_getOptionData("enablePrecisionSnap") then
		local step = tonumber(exports.editor_gui:sx_getOptionData("precisionLevel"))
		if getElementType(element) == "water" then
			-- EDF snaps the translation to the native XY grid. Preserve the
			-- exact water level during horizontal keyboard movement.
			local _, _, currentZ = getElementPosition(element)
			if z ~= currentZ then z = Movement.snap(z, step) end
		else
			x, y, z = Movement.snap(x, step), Movement.snap(y, step), Movement.snap(z, step)
		end
	end
	if Group.active then return Group.translate(x, y, z, vertical) end
	if (math.abs(x) > 3000 or math.abs(y) > 3000) and getElementType(element) == "building" then return false end
	if vertical and getElementType(element) == "editorColPolygon" then
		local _, _, oldZ = getElementPosition(element)
		if not setElementPosition(element, x, y, z) then return false end
		local _, _, newZ = getElementPosition(element)
		Movement.shiftPolygon(element, newZ - oldZ)
		return true
	end
	if getElementType(element) == "water" or exports.edf:isRotatableMarker(element) then
		return exports.edf:edfSetElementPosition(element, x, y, z)
	end
	return setElementPosition(element, x, y, z)
end

-- Track the physical handle, but send changes against its selected EDF owner.
local previous

function Movement.snapshot(handle)
	if not isElement(handle) or isElementLocal(handle) then return {} end
	local kind = getElementType(handle)
	local state = {position = {getElementPosition(handle)}}
	if kind == "object" or kind == "building" or kind == "vehicle" then
		state.rotation = {getElementRotation(handle, "ZYX")}
		if kind == "object" and not getElementData(handle, "edf:dummy", false) then
			state.scale = getObjectScale(handle)
		end
	elseif kind == "ped" or kind == "player" then
		state.rotation = {getElementRotation(handle, "default", true)}
	elseif kind == "editorEffect" or kind == "editorLight" or kind == "editorSearchLight" then
		state.rotation = {exports.edf:edfGetElementRotation(handle)}
	elseif kind == "editorColPolygon" then
		state.minZ = getElementData(handle, "minZ", false) or ""
		state.maxZ = getElementData(handle, "maxZ", false) or ""
	elseif kind == "marker" then
		state.size = getMarkerSize(handle)
		if exports.edf:isRotatableMarker(handle) then
			state.target = getElementData(handle, "target") or ""
		end
	end
	return state
end

function Movement.begin(handle)
	previous = Movement.snapshot(handle)
end

local function changed(value, old)
	if type(value) ~= "table" or type(old) ~= "table" then return value ~= old end
	return value[1] ~= old[1] or value[2] ~= old[2] or value[3] ~= old[3]
end

function Movement.changes(handle, baseline)
	local current = Movement.snapshot(handle)
	local changes = {}
	for field, value in pairs(current) do
		if not baseline or changed(value, baseline[field]) then changes[field] = value end
	end

	return changes, current
end

function Movement.sync(element, handle, dropping, releaseLock)
	if Group.active then return end
	if not isElement(element) or isElementLocal(element) then return end
	local changes, current = Movement.changes(handle, previous)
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
