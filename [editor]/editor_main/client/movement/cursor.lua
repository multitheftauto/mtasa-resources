-- Mouse placement uses either the screen cursor or the freecam crosshair.
local screenX, screenY = guiGetScreenSize()

local function trace(element, x, y, z, tx, ty, tz)
	return processLineOfSight(x, y, z, tx, ty, tz, true, true, true, true, true, true, false, true, element)
end

local function distanceSquared(x, y, z, tx, ty, tz)
	return (tx - x)^2 + (ty - y)^2 + (tz - z)^2
end

local function moveTo(state, x, y, z)
	if state.area then
		local w, h = getRadarAreaSize(state.element)
		x, y, z = x - w / 2, y - h / 2, 0
	end
	Movement.setPosition(state.element, x, y, z)
end

local function place(state, x, y, z)
	local element = state.element
	if state.vehicle and state.model ~= getElementModel(element) then
		-- A newly selected vehicle may still be streaming in after the model browser closes.
		local minZ = select(3, getElementBoundingBox(element))
		local base = getElementDistanceFromCentreOfMassToBaseOfModel(element)
		if not minZ or not base or base == 0 then
			Movement.setPosition(element, x, y, z)
			return false
		end
		state.minZ, state.base, state.model = minZ, base, getElementModel(element)
	end
	if state.bounds then
		local hit, _, _, ground = trace(element, x, y, z + 0.05, x, y, z + state.minZ)
		if hit then
			local offset = state.base or exports.edf:edfGetElementDistanceToBase(element)
			z = ground + offset
		end
	end
	moveTo(state, x, y, z)
	return true
end

local function aim(state, cx, cy, cz, x, y, z)
	local cursor = state.cursor
	-- A freecam ray ends at the zoom distance. Cursor rays extend to the
	-- zoom limit, so their hits need a separate distance check.
	if not cursor then
		local length = getDistanceBetweenPoints3D(cx, cy, cz, x, y, z)
		if length == 0 then return end
		x = cx + (x - cx) / length * Movement.maxDistance
		y = cy + (y - cy) / length * Movement.maxDistance
		z = cz + (z - cz) / length * Movement.maxDistance
	end

	local surface, sx, sy, sz = trace(state.element, cx, cy, cz, x, y, z)
	local water, wx, wy, wz = testLineAgainstWater(cx, cy, cz, x, y, z)
	-- Freecam compares raised pickup/marker positions, cursor compares raw hits.
	local lift = cursor and 0 or state.lift
	local limit = cursor and Movement.maxDistance^2 or math.huge
	local groundDistance = surface and distanceSquared(cx, cy, cz, sx, sy, sz + lift) or math.huge
	local waterDistance = water and distanceSquared(cx, cy, cz, wx, wy, wz + lift) or math.huge
	if surface and groundDistance <= limit and groundDistance <= waterDistance then
		return place(state, sx, sy, sz + state.lift)
	elseif water and waterDistance <= limit then
		return place(state, wx, wy, wz + state.lift)
	elseif cursor then
		local length = math.sqrt(distanceSquared(cx, cy, cz, x, y, z))
		if length == 0 then return end
		local ratio = Movement.maxDistance / length
		moveTo(state, cx + (x - cx) * ratio, cy + (y - cy) * ratio, cz + (z - cz) * ratio)
	else
		moveTo(state, x, y, z)
	end
end

local function selection(element, cursor)
	local kind = getElementType(element)
	local edfRotation = kind == "editorEffect" or kind == "editorLight" or kind == "editorSearchLight" or exports.edf:isRotatableMarker(element)
	if edfRotation then clearElementQuat(element) end
	local bounds = kind == "object" or kind == "building" or kind == "vehicle" or kind == "ped"
	local state = {
		element = element, cursor = cursor, bounds = bounds, vehicle = kind == "vehicle", rotatable = bounds or edfRotation,
		area = kind == "radararea",
		lift = (kind == "pickup" or kind == "marker" or kind == "blip" or kind == "editorLight") and 1 or 0,
	}
	if kind == "editorEffect" or kind == "editorSound" or kind == "editorSearchLight" then
		state.lift = 0.1
	elseif kind == "editorColShape" and getElementData(element, "type") == "Sphere" then
		state.lift = tonumber(getElementData(element, "radius")) or 3
	end
	if bounds and not state.vehicle then
		local represented = kind == "object" and exports.edf:edfGetParent(element) ~= element
		if represented then
			state.minZ = select(3, exports.edf:edfGetElementBoundingBox(element)) or 0
			if not cursor then state.base = exports.edf:edfGetElementDistanceToBase(element) end
		else
			state.minZ = select(3, getElementBoundingBox(element)) or 0
			if not cursor then state.base = getElementDistanceFromCentreOfMassToBaseOfModel(element) end
		end
	end
	return state
end

local function rotateSelection(state, key)
	local element = state.element
	local speed = Movement.rotationSpeed()
	if key == "quick_rotate_decrease" then speed = -speed end

	if Group.active then return Group.rotate(state, "yaw", speed, not getCommandState("mod_rotate_local")) end
	if getElementType(element) ~= "ped" then
		local _, _, rz = applyIncrementalRotation(element, "yaw", speed, not getCommandState("mod_rotate_local"))
		-- Attached peds do not inherit their parent's rotation.
		for _, child in ipairs(getAttachedElements(element)) do
			if getElementType(child) == "ped" then
				setElementRotation(child, 0, 0, -rz, "default", true)
			end
		end
	else
		local heading = state.heading or select(3, getElementRotation(element, "default"))
		local rz = (heading + speed) % 360
		if not state.cursor then state.heading = rz end
		setElementRotation(element, 0, 0, -rz % 360, "default", true)
	end
end

local function setup(mode, cursor)
	local event = cursor and "onClientCursorMove" or "onClientRender"
	local state, enabled, initialMove, ignoreFirst

	local function stopInitialMove()
		if initialMove and isTimer(initialMove) then killTimer(initialMove) end
		initialMove = nil
	end

	local function update(x, y)
		if EditorState.box or not state or not enabled then return end
		if not isElement(state.element) then
			mode.detachElement()
			return
		end
		if not cursor then
			aim(state, getCameraMatrix())
			-- Accumulate ped wheel steps only until the next freecam frame.
			state.heading = nil
			return
		end
		if not x or not y then
			local u, v = getCursorPosition()
			if not u or not v then return end
			x, y = u * screenX, v * screenY
		end
		local cx, cy, cz = getCameraMatrix()
		local tx, ty, tz = getWorldFromScreenPosition(x, y, Movement.zoomLimit)
		if tx and aim(state, cx, cy, cz, tx, ty, tz) then stopInitialMove() end
	end

	local function move(_, _, x, y)
		if ignoreFirst then
			ignoreFirst = false
			return
		end
		update(x, y)
	end

	local function rotate(key)
		if EditorState.box or not state or (not state.rotatable and not Group.active) then return end
		if not getCommandState("mod_rotate") and not getCommandState("mod_rotate_local") then return end
		if not isElement(state.element) then return end
		rotateSelection(state, key)
	end

	local function zoom(key)
		if not EditorState.box and Movement.zoom(key) and cursor then update() end
	end

	local function bindWheel(bind)
		bind("quick_rotate_increase", "down", rotate)
		bind("quick_rotate_decrease", "down", rotate)
		bind("zoom_in", "down", zoom)
		bind("zoom_out", "down", zoom)
	end

	function mode.enable()
		if enabled then return cursor end
		enabled = true
		ignoreFirst = cursor
		addEventHandler(event, root, move)
		bindWheel(bindControl)
		-- Wait for MTA to finish switching cursor modes.
		if cursor then
			-- Retry a missed initial ray while the map streams back in, even with a stationary cursor.
			initialMove = setTimer(function()
				ignoreFirst = false
				update()
			end, 50, state.vehicle and 20 or 1)
		end
		return true
	end

	function mode.disable()
		if not enabled then return cursor end
		enabled = false
		stopInitialMove()
		removeEventHandler(event, root, move)
		bindWheel(unbindControl)
		return true
	end

	function mode.attachElement(element)
		if state or not isElement(element) or isCursorShowing() ~= cursor then return false end
		state = selection(element, cursor)
		mode.enable()
		return true
	end

	function mode.detachElement()
		if not state then return false end
		mode.disable()
		state = nil
		return true
	end
end

setup(Movement.cursor, true)
setup(Movement.freecam, false)
