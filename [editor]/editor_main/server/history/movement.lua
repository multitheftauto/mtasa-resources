local history = EditorState.history

local function snapshot(element)
	local x, y, z = edf.edfGetElementPosition(element)
	local rx, ry, rz = edf.edfGetElementRotation(element)
	return {
		x = x, y = y, z = z, rx = rx, ry = ry, rz = rz,
		scale = edf.edfGetElementScale(element),
		size = getElementType(element) == "marker" and getMarkerSize(element),
		target = edf.isRotatableMarker(element) and (getElementData(element, "target") or ""),
	}
end

local function restore(element, state)
	if state.x and state.y and state.z then
		if not edf.edfSetElementPosition(element, state.x, state.y, state.z) then return false end
	end
	-- A marker target is an absolute point. Euler angles alone lose its distance.
	if state.target then
		if not edf.edfSetElementProperty(element, "target", state.target) then return false end
	elseif state.rx and state.ry and state.rz and not edf.edfSetElementRotation(element, state.rx, state.ry, state.rz) then
		return false
	end
	if state.scale and not edf.edfSetElementScale(element, state.scale) then return false end
	if state.size and not edf.edfSetElementProperty(element, "size", state.size) then return false end
	return true
end

local function apply(action, forward)
	local target = forward and action.after or action.before
	if restore(action.element, target) then return true end
	restore(action.element, forward and action.before or action.after)
	return false
end

local function moved(before, after)
	return before.x ~= after.x or before.y ~= after.y or before.z ~= after.z
		or before.rx ~= after.rx or before.ry ~= after.ry or before.rz ~= after.rz
		or before.scale ~= after.scale or before.size ~= after.size or before.target ~= after.target
end

function history.beginMovement(element)
	history.selected[element] = snapshot(element)
end

-- Property edits have their own history entry even when applied during selection.
function history.refreshSelection(element)
	if history.selected[element] then history.selected[element] = snapshot(element) end
end

function history.finishMovement(element, player)
	local before = history.selected[element]
	local placing = history.justCreated[element]
	history.selected[element], history.justCreated[element] = nil, nil
	if not before then return end
	local after = snapshot(element)
	if not moved(before, after) then return end
	if not history.allowed(player, "move", element) then
		restore(element, before)
	elseif not placing then
		history.record({ kind = "move", element = element, before = before, after = after, apply = apply })
	end
end
