local definitionState = EditorState.definitions

local function syncElementPosition(element, value)
	local x, y, z = unpack(value)
	return edf.edfSetElementPosition(element, x, y, z)
end

local function syncElementRotation(element, value)
	local rx, ry, rz
	if type(value) == "number" then --Z rotation
		rx, ry, rz = 0, 0, value
	else --XYZ rotation
		rx, ry, rz = unpack(value)
	end
	return edf.edfSetElementRotation(element, rx, ry, rz, "ZYX")
end

local function syncElementScale(element, scale)
	return edf.edfSetElementScale(element, scale)
end

local function syncElementDimension(element, dim)
	return setElementData(element, "me:dimension", dim)
end

local function syncElementInterior(element, int)
	return edf.edfSetElementInterior(element, int)
end

local function syncElementAlpha(element, alpha)
	return edf.edfSetElementAlpha(element, alpha)
end

local function syncParent(element, parent)
	return setElementData(element, "me:parent", parent)
end

local function syncID(element, id)
	if id == "" then
		--force a reassign. blank the ID first to avoid ID number changing
		setElementID(element, "")
		assignID(element)
	else
		setElementID(element, id)
		setElementData(element, "me:ID", id)
		setElementData(element, "id", id)
		removeElementData(element, "me:autoID")
	end
end

local specialSyncers = {
	position = syncElementPosition,
	rotation = syncElementRotation,
	scale = syncElementScale,
	dimension = syncElementDimension,
	interior = syncElementInterior,
	alpha = syncElementAlpha,
	parent = syncParent,
	id = syncID,
}

local history = EditorState.history

local function syncField(element, property, value)
	if specialSyncers[property] then
		return specialSyncers[property](element, value) ~= false
	end

	local definition = definitionState.loaded[edf.edfGetCreatorResource(element)]
	local elementType = definition and definition.elements[getElementType(element)]
	local field = elementType and elementType.data[property]
	local reference = field and field.datatype == "element"
	local previous = reference and edf.edfGetElementProperty(element, property)
	if not edf.edfSetElementProperty(element, property, value) then return false end
	if reference then
		if isElement(previous) then
			local refs = getElementData(previous, "me:references") or {}
			if refs[element] == property then
				refs[element] = nil
				setElementData(previous, "me:references", refs)
			end
		end
		if isElement(value) then
			local refs = getElementData(value, "me:references") or {}
			refs[element] = property
			setElementData(value, "me:references", refs)
		end
	end

	if getElementData(element, "me:autoID") then
		setElementID(element, "")
		assignID(element)
	end
	return true
end

local function getSyncElement(element)
	if element then return element end
	local locked = getLockedElement(client)
	if locked and (source == locked or edf.edfGetParent(source) == locked) then return locked end
end

local function finite(value)
	return type(value) == "number" and math.abs(value) < math.huge
end

local function vector(value)
	return type(value) == "table" and #value == 3 and finite(value[1]) and finite(value[2]) and finite(value[3])
end

local function validMovement(element, changes)
	local kind = getElementType(edf.edfGetHandle(element) or element)
	if changes.position ~= nil and not vector(changes.position) then return false end
	if changes.rotation ~= nil then
		if kind ~= "object" and kind ~= "vehicle" and kind ~= "ped" and kind ~= "player" then return false end
		if not vector(changes.rotation) then return false end
	end
	if changes.scale ~= nil and (kind ~= "object" or not finite(changes.scale)) then return false end
	if changes.size ~= nil and (kind ~= "marker" or not finite(changes.size)) then return false end
	if changes.target ~= nil and (not edf.isRotatableMarker(element) or type(changes.target) ~= "string") then return false end
	return true
end

-- Apply position before marker targets. Never accept arbitrary property names here.
local movementFields = {"position", "rotation", "scale", "target", "size"}
local function syncMovement(changes)
	if type(changes) ~= "table" or not next(changes) then return end
	if not client or getLockedElement(client) ~= source or not history.selected[source] then return end
	if not history.allowed(client, "move", source) then
		editor_gui.outputMessage("You don't have permissions to move that element!", client, 255, 0, 0)
		return
	end
	if not validMovement(source, changes) then return end
	for _, field in ipairs(movementFields) do
		if changes[field] ~= nil then syncField(source, field, changes[field]) end
	end
end
addEventHandler("syncMovement", root, syncMovement)

addEventHandler("onElementDrop", root, function(changes, releaseLock)
	if not client or getLockedElement(client) ~= source then return end
	syncMovement(changes)
	history.finishMovement(source, client)
	-- Deleting the selection retains its lock until doDestroyElement runs.
	if releaseLock ~= false then setLockedElement(client, nil) end
end)

-- Keep the field list separately because nil means a property was removed.
local function apply(action, forward)
	local from = forward and action.before or action.after
	local to = forward and action.after or action.before
	for index, field in ipairs(action.fields) do
		if not syncField(action.element, field, to[field]) then
			for i = index - 1, 1, -1 do
				local previous = action.fields[i]
				syncField(action.element, previous, from[previous])
			end
			return false
		end
	end
	history.refreshSelection(action.element)
	return true
end

addEventHandler("syncProperties", root, function(before, after, element)
	local target = getSyncElement(element)
	if not isElement(target) or type(before) ~= "table" or type(after) ~= "table" then return end
	if not history.allowed(client, "properties", target) then
		editor_gui.outputMessage("You don't have permissions to edit element properties!", client, 255, 0, 0)
		return
	end

	local fields = {}
	for field, value in pairs(after) do
		if before[field] ~= value then table.insert(fields, field) end
	end
	for field in pairs(before) do
		if after[field] == nil then table.insert(fields, field) end
	end
	if #fields == 0 then return end
	local action = {
		kind = "properties", element = target, apply = apply,
		before = before, after = after, fields = fields,
	}
	if apply(action, true) then history.record(action) end
end)
