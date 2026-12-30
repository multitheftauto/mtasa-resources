local history = EditorState.history

function history.captureMovement(element)
	local x, y, z = edf.edfGetElementPosition(element)
	local rx, ry, rz = edf.edfGetElementRotation(element)
	local kind = getElementType(element)
	local scale, scaleY, scaleZ
	if kind == "object" then
		scale, scaleY, scaleZ = getObjectScale(element)
	else
		scale = edf.edfGetElementScale(element)
	end
	return {
		x = x, y = y, z = z, rx = rx, ry = ry, rz = rz,
		scale = scale, scaleY = scaleY, scaleZ = scaleZ,
		size = kind == "marker" and getMarkerSize(element),
		minZ = kind == "editorColPolygon" and (getElementData(element, "minZ", false) or ""),
		maxZ = kind == "editorColPolygon" and (getElementData(element, "maxZ", false) or ""),
		target = edf.isRotatableMarker(element) and (getElementData(element, "target") or ""),
	}
end

function history.restoreMovement(element, state)
	if state.x and state.y and state.z then
		if not edf.edfSetElementPosition(element, state.x, state.y, state.z) then return false end
	end
	if state.minZ then
		if not edf.edfSetElementProperty(element, "minZ", state.minZ) then return false end
		if not edf.edfSetElementProperty(element, "maxZ", state.maxZ) then return false end
	end
	-- A marker target is an absolute point. Euler angles alone lose its distance.
	if state.target then
		if not edf.edfSetElementProperty(element, "target", state.target) then return false end
	elseif state.rx and state.ry and state.rz and not edf.edfSetElementRotation(element, state.rx, state.ry, state.rz) then
		return false
	end
	if state.scaleY then
		if not setObjectScale(element, state.scale, state.scaleY, state.scaleZ) then return false end
	elseif state.scale and not edf.edfSetElementScale(element, state.scale) then
		return false
	end
	if state.size and not edf.edfSetElementProperty(element, "size", state.size) then return false end
	return true
end

local function apply(action, forward)
	local target = forward and action.after or action.before
	if history.restoreMovement(action.element, target) then return true end
	history.restoreMovement(action.element, forward and action.before or action.after)
	return false
end

local function moved(before, after)
	return before.x ~= after.x or before.y ~= after.y or before.z ~= after.z
		or before.rx ~= after.rx or before.ry ~= after.ry or before.rz ~= after.rz
		or before.minZ ~= after.minZ or before.maxZ ~= after.maxZ
		or before.scale ~= after.scale or before.scaleY ~= after.scaleY or before.scaleZ ~= after.scaleZ
		or before.size ~= after.size or before.target ~= after.target
end

function history.beginMovement(element, before)
	history.selected[element] = before or history.captureMovement(element)
end

-- A property edit ends the current move without ending the selection.
function history.finishMovement(element, player, keepSelected)
	local before = history.selected[element]
	-- Only the creator's initial placement belongs to the create action.
	local placing = player and history.justCreated[element] == player
	if not keepSelected then history.selected[element] = nil end
	if not before then return end
	history.justCreated[element] = nil
	local after = history.captureMovement(element)
	if not moved(before, after) then return end
	if not ElementEdit.allowed(player, "move", element) then
		history.restoreMovement(element, before)
		return
	end
	if keepSelected then history.selected[element] = after end
	if not placing then
		history.record({ kind = "move", element = element, before = before, after = after, apply = apply })
	end
end
