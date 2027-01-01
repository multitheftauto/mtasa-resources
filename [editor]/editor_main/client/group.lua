local editor = EditorState
Group = {limit = 500}
local current, pendingClone
local pendingMoves = {}
local serial = 0
local pivotMode = "Centre"
local nextPivot = {Centre = "Primary", Primary = "Individual", Individual = "Centre"}
addEvent("onEditorSelectionChanged")

function Group.updateHUD()
	local count = current and #current.elements or (editor.selectedPart and 1 or 0)
	triggerEvent("onEditorSelectionChanged", localPlayer, count, pivotMode, editor.submode == editor.MOUSE_SUBMODE)
end

function getSelectedElements()
	if current then return {unpack(current.elements)} end
	return editor.selectedElement and {editor.selectedElement} or {}
end

function Group.contains(element)
	return current and current.lookup[element]
end

function Group.handleFor(element)
	if not isElement(element) or isElementLocal(element) or isElementLocked(element) then return end
	local owner = getElementData(element, "me:locked")
	if owner and owner ~= localPlayer then return end
	local handle = edf.edfGetHandle(element) or element
	if not isElement(handle) then return end
	local kind = getElementType(handle)
	if not isElementLocal(handle) and (kind == "object" or kind == "building" or kind == "vehicle" or kind == "ped"
		or kind == "pickup" or kind == "marker" or Polygon.isShape(kind)
		or kind == "radararea" or kind == "blip" or kind == "editorEffect" or kind == "editorLight" or kind == "editorSearchLight" or kind == "editorSound" or kind == "water") then return handle end
end

local function choose(elements, mode)
	if #elements > Group.limit then
		editor_gui.outputMessage("Select up to " .. Group.limit .. " elements.", 255, 180, 0)
		return
	end
	for _, element in ipairs(elements) do
		if not Group.handleFor(element) then
			editor_gui.outputMessage("Cannot add a locked or non-movable element.", 255, 180, 0)
			return
		end
	end
	if #elements == 0 then return dropElement(true) end
	return selectElement(elements[1], mode, false, true, false, true, #elements > 1 and elements)
end

function isGroupSelectable(element)
	return isElement(element) and getElementType(getElementParent(element)) == "mapContainer"
		and Group.handleFor(element) ~= nil
end

-- Apply a browser selection in one operation, preserving the order of unaffected members.
function setElementsSelected(elements, state)
	local selected, seen = {}, {}
	local previous = getSelectedElements()
	if state then
		for _, element in ipairs(previous) do
			selected[#selected + 1] = element
			seen[element] = true
		end
		for _, element in ipairs(elements) do
			if not seen[element] and isGroupSelectable(element) then
				selected[#selected + 1] = element
				seen[element] = true
				if #selected > Group.limit then break end
			end
		end
		if #selected == #previous then return false end
	else
		for _, element in ipairs(elements) do seen[element] = true end
		for _, element in ipairs(previous) do
			if not seen[element] then selected[#selected + 1] = element end
		end
	end
	return choose(selected, editor.KEYBOARD_SUBMODE)
end

function Group.addElements(elements)
	local selected = getSelectedElements()
	local initial = #selected
	for _, element in ipairs(elements) do
		if element ~= editor.selectedElement and not Group.contains(element) then
			table.insert(selected, element)
		end
	end
	if #selected > initial then return choose(selected, editor.KEYBOARD_SUBMODE) end
end

function Group.toggle(element)
	if isColPatchObject(element) then return end
	element = edf.edfGetAncestor(element)
	local elements = getSelectedElements()
	for i, selected in ipairs(elements) do
		if selected == element then
			table.remove(elements, i)
			return choose(elements, editor.KEYBOARD_SUBMODE)
		end
	end
	table.insert(elements, element)
	return choose(elements, editor.KEYBOARD_SUBMODE)
end

function Group.pick(element, mode)
	local index = Group.contains(edf.edfGetAncestor(element))
	if index == 1 and mode == editor.submode then return true end
	local elements = getSelectedElements()
	table.insert(elements, 1, table.remove(elements, index))
	return choose(elements, mode)
end

local function draw()
	if not current or editor.suspended then return end
	for i, item in ipairs(current.items) do
		local x, y = getScreenFromWorldPosition(editor.handlePosition(item.handle))
		if x then
			local color = i == 1 and current.primaryColor or current.memberColor
			dxDrawRectangle(x - 5, y - 5, 10, 10, current.borderColor)
			dxDrawRectangle(x - 3, y - 3, 6, 6, color)
		end
	end
end

-- Keep scalar-first ordering throughout the group transform.
local function multiply(a, b)
	local w, x, y, z = a[1], a[2], a[3], a[4]
	return {
		w*b[1] - x*b[2] - y*b[3] - z*b[4],
		w*b[2] + x*b[1] + y*b[4] - z*b[3],
		w*b[3] + y*b[1] + z*b[2] - x*b[4],
		w*b[4] + z*b[1] + x*b[3] - y*b[2],
	}
end

local function inverse(q)
	return {q[1], -q[2], -q[3], -q[4]}
end

local function transform(point, pivot, q, offset)
	pivot, q, offset = pivot or current.pivot, q or current.rotation, offset or current.offset
	-- Rotate with two cross products without allocating per-element quaternions.
	local x, y, z = point[1] - pivot[1], point[2] - pivot[2], point[3] - pivot[3]
	local w, a, b, c = q[1], q[2], q[3], q[4]
	local u, v, t = 2 * (b*z - c*y), 2 * (c*x - a*z), 2 * (a*y - b*x)
	return point[1] + offset[1] + w*u + b*t - c*v,
		point[2] + offset[2] + w*v + c*u - a*t,
		point[3] + offset[3] + w*t + a*v - b*u
end

local function preview(rotating, inPlace)
	current.dirty = true
	local previous, angles
	for _, item in ipairs(current.items) do
		local handle = item.handle
		if not inPlace then
			if getElementType(handle) == "water" then
				exports.edf:edfSetElementPosition(handle, transform(item.position))
			else
				setElementPosition(handle, transform(item.position))
			end
		end
		if item.targetPoint then
			local x, y, z = transform(item.rotatedTarget or item.targetPoint)
			setMarkerTarget(handle, x, y, z)
			setElementData(handle, "target", ("%.9g,%.9g,%.9g"):format(x, y, z), false)
		elseif rotating and item.rotation then
			if item.orientation ~= previous then
				angles = getEulerFromQuat(multiply(current.rotation, item.orientation))
				previous = item.orientation
			end
			if item.emitter then
				exports.edf:edfSetElementRotation(handle, angles[1], angles[2], angles[3], false)
			elseif item.ped then
				setElementRotation(handle, 0, 0, angles[3], "default", true)
			else
				setElementRotation(handle, angles[1], angles[2], angles[3], "ZYX")
			end
		end
	end
	return true
end

function Group.translate(x, y, z, vertical)
	local px, py, pz = transform(current.items[1].position)
	local dx, dy, dz = x - px, y - py, z - pz
	-- Freecam can return the same snapped destination every render frame.
	if dx*dx + dy*dy + dz*dz < 1e-16 then return true end
	if vertical and dz ~= 0 then
		for _, item in ipairs(current.items) do
			if item.minZ ~= nil then Movement.shiftPolygon(item.handle, dz) end
		end
	end
	local t = current.offset
	t[1], t[2], t[3] = t[1] + dx, t[2] + dy, t[3] + dz
	return preview(false)
end

local function normalize(q)
	local length = math.sqrt(q[1]^2 + q[2]^2 + q[3]^2 + q[4]^2)
	for i = 1, 4 do q[i] = q[i] / length end
	return q
end

local zero = {0, 0, 0}

-- Keep individual edits in the group's coordinate system so switching pivots
-- preserves both the original undo snapshot and the current arrangement.
local function rotateIndividually(delta, world)
	local q = current.rotation
	if world then delta = multiply(multiply(inverse(q), delta), q) end
	local previous, rotated
	for _, item in ipairs(current.items) do
		if item.rotation or item.targetPoint then
			local base = item.orientation
			if base ~= previous then
				rotated = normalize(world and multiply(delta, base) or multiply(base, delta))
				previous = base
			end
			item.originalOrientation = item.originalOrientation or base
			item.orientation = rotated
			if item.targetPoint then
				item.rotatedTarget = {transform(item.targetPoint, item.position, rotated, zero)}
			end
		end
	end
	current.individual = true
	preview(true, true)
end

local function orient(state, q)
	current.rotation = normalize(q)
	preview(true)
	if state.x then state.x, state.y, state.z = getElementPosition(state.element) end
end

function Group.rotate(state, axis, angle, world)
	local delta = getQuatFromEuler({axis == "roll" and angle or 0, axis == "pitch" and angle or 0, axis == "yaw" and angle or 0})
	if pivotMode == "Individual" then return rotateIndividually(delta, world) end
	local q = current.rotation
	if not world then
		local base = current.items[1].orientation
		delta = multiply(multiply(base, delta), inverse(base))
	end
	orient(state, world and multiply(delta, q) or multiply(q, delta))
end

function Group.reset(state)
	local q = current.rotation
	if current.individual then
		for _, item in ipairs(current.items) do
			item.orientation = item.originalOrientation or item.orientation
			item.originalOrientation, item.rotatedTarget = nil, nil
		end
		current.individual = nil
	elseif q[2] == 0 and q[3] == 0 and q[4] == 0 then
		return
	end
	orient(state, {1, 0, 0, 0})
end

local identity = {1, 0, 0, 0}

function Group.begin(elements, disableChildren)
	serial = serial + 1
	local group = {id = serial, elements = elements, items = {}, lookup = {}, collisions = {},
		primaryColor = tocolor(255, 225, 0), memberColor = tocolor(75, 255, 115), borderColor = tocolor(0, 0, 0, 190),
		rotation = {1, 0, 0, 0}, offset = {0, 0, 0}, pivot = {0, 0, 0}}
	for i, element in ipairs(elements) do
		local handle = Group.handleFor(element)
		local item = Movement.snapshot(handle)
		item.handle = handle
		local kind = getElementType(handle)
		item.ped = kind == "ped"
		item.emitter = kind == "editorEffect" or kind == "editorLight" or kind == "editorSearchLight"
		-- Repeated props often have identical orientations. Their immutable bases can be shared.
		local last, r = group.items[i - 1], item.rotation
		if not r or (r[1] == 0 and r[2] == 0 and r[3] == 0) then
			item.orientation = identity
		elseif last and last.rotation and r[1] == last.rotation[1] and r[2] == last.rotation[2] and r[3] == last.rotation[3] then
			item.orientation = last.orientation
		else
			item.orientation = getQuatFromEuler(r)
		end
		if item.target then
			local x, y, z = getMarkerTarget(handle)
			if item.target == "" and getMarkerType(handle) == "ring" then
				x, y, z = item.position[1] + 1, item.position[2], item.position[3]
			end
			if item.target ~= "" then
				local parts = split(item.target, 44)
				x, y, z = tonumber(parts[1]), tonumber(parts[2]), tonumber(parts[3])
			end
			item.targetPoint = x and y and z and {x, y, z} or nil
		end
		for j = 1, 3 do group.pivot[j] = group.pivot[j] + item.position[j] / #elements end
		group.items[i] = item
		group.lookup[element], group.lookup[handle] = i, i
		if editor.submode == editor.MOUSE_SUBMODE then
			disableChildren(element)
			if getElementCollisionsEnabled(handle) then
				group.collisions[handle] = true
				setElementCollisionsEnabled(handle, false)
			end
		end
	end
	group.centre = group.pivot
	if pivotMode == "Primary" then group.pivot = group.items[1].position end
	current, Group.active = group, true
	addEventHandler("onClientRender", root, draw)
	triggerServerEvent("editor:selectGroup", resourceRoot, group.id, elements)
end

local function restore(group, rejected)
	for _, item in ipairs(group.items) do
		local handle = item.handle
		if isElement(handle) and not Group.contains(handle) and not (rejected and handle == editor.selectedPart) then
			setElementPosition(handle, unpack(item.position))
			if item.minZ ~= nil then
				setElementData(handle, "minZ", item.minZ, false)
				setElementData(handle, "maxZ", item.maxZ, false)
			end
			if item.emitter then
				local r = item.rotation
				exports.edf:edfSetElementRotation(handle, r[1], r[2], r[3], false)
			elseif item.rotation then
				local r = item.rotation
				setElementRotation(handle, r[1], r[2], r[3], item.ped and "default" or "ZYX", true)
			end
			if item.targetPoint then
				setMarkerTarget(handle, unpack(item.targetPoint))
				setElementData(handle, "target", item.target, false)
			end
		end
	end
end

function getGroupPropertyFields()
	if not current then return false end
	return {id = current.id, fields = GroupFields.common(current.elements)}
end

function applyGroupProperties(id, values)
	if not current or current.id ~= id then return false, "The selection changed. Reopen Properties." end
	local fields = GroupFields.common(current.elements, values.model)
	for name, value in pairs(values) do
		if not GroupFields.valid(name, fields[name], value) then
			return false, "Invalid or incompatible value for " .. name .. "."
		end
	end
	return dropElement(true, false, "properties", values)
end

function Group.finish(operation, cloneDrop, properties)
	removeEventHandler("onClientRender", root, draw)
	local group = current
	current, Group.active = nil, false
	for handle in pairs(group.collisions) do
		if isElement(handle) then setElementCollisionsEnabled(handle, true) end
	end
	-- Avoid taking another snapshot and sending hundreds of empty tables for a selection-only edit.
	local changes, moved = {}, false
	for i, item in ipairs(group.items) do
		local handle = item.handle
		if isElement(handle) then
			clearElementQuat(handle)
			if group.dirty and operation ~= "cancel" then
				changes[i] = Movement.changes(handle, item)
				if next(changes[i]) then moved = true end
			end
		end
	end
	if operation == "cancel" and group.dirty then restore(group) end
	if operation == "clone" then
		pendingClone = {id = group.id, mode = cloneDrop and editor.MOUSE_SUBMODE or editor.submode}
	end
	if moved then pendingMoves[group.id] = group end
	triggerServerEvent("editor:finishGroup", resourceRoot, group.id, moved and changes or {}, operation or "drop", properties)
end

function Group.cancelPendingClone()
	pendingClone = nil
end

addEvent("editor:groupCloned", true)
addEventHandler("editor:groupCloned", resourceRoot, function(id, copies)
	if not pendingClone or pendingClone.id ~= id then return end
	local request = pendingClone
	-- Allow streamed EDF handles to arrive before attaching, as for single clones.
	setTimer(function()
		if pendingClone ~= request then return end
		pendingClone = nil
		if serial == id and not editor.selectedElement and not editor.suspended then choose(copies, request.mode) end
	end, 100, 1)
end, false)

addEvent("editor:groupMoved", true)
addEventHandler("editor:groupMoved", resourceRoot, function(id)
	pendingMoves[id] = nil
end, false)

addEvent("editor:groupRejected", true)
addEventHandler("editor:groupRejected", resourceRoot, function(id)
	if current and current.id == id then dropElement(true, false, "cancel") end
	if pendingClone and pendingClone.id == id then pendingClone = nil end
	if pendingMoves[id] then
		restore(pendingMoves[id], true)
		pendingMoves[id] = nil
	end
	editor_gui.outputMessage("Group edit failed. Check element locks and permissions.", 255, 130, 0)
end, false)

local function setPivot(mode)
	if pivotMode == mode then return end
	pivotMode = mode
	if not current or mode == "Individual" then return end
	local point = current.items[1].position
	local x, y, z = transform(point)
	current.pivot = mode == "Primary" and point or current.centre
	Group.translate(x, y, z)
end

function Group.togglePivot()
	if editor.box or not current then return end
	setPivot(nextPivot[pivotMode])
	Group.updateHUD()
end

local defaultPivot
function setMultiSelectOptions(mode)
	-- Keep a temporary pivot override when unrelated options are confirmed.
	if not nextPivot[mode] then mode = "Centre" end
	if defaultPivot ~= mode then
		defaultPivot = mode
		setPivot(mode)
	end
	if editor.selectedElement then Group.updateHUD() end
end

function Group.cancel()
	if not (current or editor.box) or editor.suspended or isMTAWindowActive() then return end
	local selecting = editor.box
	editor.cancelClick()
	if not selecting then dropElement(true, false, "cancel") end
	return true
end

-- Escape is reserved by MTA and cannot be registered with bindKey.
addEventHandler("onClientKey", root, function(key, down)
	if down and key == "escape" and Group.cancel() then cancelEvent() end
end)
