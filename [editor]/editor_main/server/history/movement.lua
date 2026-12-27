local history = EditorState.history

local function snapshot(element)
	local x, y, z = edf.edfGetElementPosition(element)
	local rx, ry, rz = edf.edfGetElementRotation(element)
	return {
		x = x, y = y, z = z, rx = rx, ry = ry, rz = rz,
		scale = edf.edfGetElementScale(element),
		size = getElementType(element) == "marker" and getMarkerSize(element),
	}
end

local function restore(element, state)
	if state.x and state.y and state.z then
		if not edf.edfSetElementPosition(element, state.x, state.y, state.z) then return false end
	end
	if state.rx and state.ry and state.rz and not edf.edfSetElementRotation(element, state.rx, state.ry, state.rz) then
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
		or before.scale ~= after.scale or before.size ~= after.size
end

addEventHandler("onElementSelect", root, function()
	history.selected[source] = snapshot(source)
end)

-- Property edits have their own history entry even when applied during selection.
function history.refreshSelection(element)
	if history.selected[element] then history.selected[element] = snapshot(element) end
end

addEventHandler("onElementDrop", root, function()
	local before = history.selected[source]
	local placing = history.justCreated[source]
	history.selected[source], history.justCreated[source] = nil, nil
	if not before then return end
	local after = snapshot(source)
	if not moved(before, after) then return end
	if not history.allowed(client, "move", source) then
		restore(source, before)
		editor_gui.outputMessage("You don't have permissions to move that element!", client, 255, 0, 0)
	elseif not placing then
		history.record({ kind = "move", element = source, before = before, after = after, apply = apply })
	end
end)
