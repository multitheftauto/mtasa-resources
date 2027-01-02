local definitionState = EditorState.definitions

local function syncElementPosition(element, value)
	local x, y, z = unpack(value)
	if getElementType(element) == "building" and (math.abs(x) > 3000 or math.abs(y) > 3000) then return false end
	return edf.edfSetElementPosition(element, x, y, z)
end

local function syncElementRotation(element, value, order)
	local rx, ry, rz
	if type(value) == "number" then --Z rotation
		rx, ry, rz = 0, 0, value
	else --XYZ rotation
		rx, ry, rz = unpack(value)
	end
	return edf.edfSetElementRotation(element, rx, ry, rz, order)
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
	local seen = {[element] = true}
	local ancestor = parent
	while ancestor do
		if seen[ancestor] or not isElement(ancestor) or getElementParent(ancestor) ~= EditorState.map.container then return false end
		if getElementData(ancestor, "me:hidden", false) then return false end
		seen[ancestor] = true
		ancestor = getElementData(ancestor, "me:parent", false)
	end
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
}

local history = EditorState.history

local function syncField(element, property, value, order)
	if specialSyncers[property] then
		return specialSyncers[property](element, value, order) ~= false
	end

	local definition = definitionState.loaded[edf.edfGetCreatorResource(element)]
	local elementType = definition and definition.elements[getElementType(element)]
	local field = elementType and elementType.data[property]
	local reference = field and field.datatype == "element"
	if reference and isElement(value) and getElementData(value, "me:hidden", false) then return false end
	if not edf.edfSetElementProperty(element, property, value) then return false end

	return true
end

local function finite(value)
	return type(value) == "number" and math.abs(value) < math.huge
end

function ElementEdit.isVector(value)
	return type(value) == "table" and #value == 3 and finite(value[1]) and finite(value[2]) and finite(value[3])
end

local movementFields = {"position", "rotation", "scale", "target", "size", "minZ", "maxZ"}
local movementKeys = {}
for _, name in ipairs(movementFields) do movementKeys[name] = true end

local function validMovement(element, changes)
	for name in pairs(changes) do
		if not movementKeys[name] then return false end
	end
	local kind = getElementType(edf.edfGetHandle(element) or element)
	if changes.position ~= nil and not ElementEdit.isVector(changes.position) then return false end
	if changes.minZ ~= nil or changes.maxZ ~= nil then
		if kind ~= "editorColPolygon" or not validatePolygonHeights(element, changes) then return false end
	end
	if changes.rotation ~= nil then
		if kind ~= "object" and kind ~= "building" and kind ~= "vehicle" and kind ~= "ped" and kind ~= "player" and kind ~= "editorEffect" and kind ~= "editorLight" and kind ~= "editorSearchLight" then return false end
		if not ElementEdit.isVector(changes.rotation) then return false end
	end
	if changes.scale ~= nil and (kind ~= "object" or not finite(changes.scale)) then return false end
	if changes.size ~= nil and (kind ~= "marker" or not finite(changes.size)) then return false end
	if changes.target ~= nil and (not edf.isRotatableMarker(element) or type(changes.target) ~= "string") then return false end
	return true
end

function ElementEdit.move(player, element, changes, startState)
	if not ElementEdit.canEdit(player, "move", element) then return false end
	if type(changes) ~= "table" or not validMovement(element, changes) then return false end

	-- Camera switches and the final drop share a single selection snapshot.
	-- A direct edit outside a selection is a complete move on its own.
	local standalone = not history.selected[element]
	local before = startState or history.captureMovement(element)
	if standalone then history.beginMovement(element, before) end
	-- Apply position before marker targets and roll back failed batches.
	for _, field in ipairs(movementFields) do
		if changes[field] ~= nil and not syncField(element, field, changes[field], "ZYX") then
			history.restoreMovement(element, before)
			if standalone then history.selected[element] = nil end
			return false
		end
	end
	if standalone then history.finishMovement(element, player) end
	return true
end

-- Keep the field list separately because nil means a property was removed.
local function apply(action, forward)
	local from = forward and action.before or action.after
	local to = forward and action.after or action.before
	if to.id and to.id ~= "" then
		local owner = getElementByID(to.id)
		if owner and owner ~= action.element then return false end
	end
	for index, field in ipairs(action.fields) do
		if field == action.dependent and to[field] == nil then
			-- Capture the new model's upgrades or the new pickup type's capped amount.
			to[field] = edf.edfGetElementProperty(action.element, field)
		end
		if not syncField(action.element, field, to[field]) then
			-- Reverting the first field also changes its dependent value.
			local last = field == action.dependent and index or index - 1
			for i = 1, last do
				local previous = action.fields[i]
				syncField(action.element, previous, from[previous])
			end
			return false
		end
	end
	-- Restart once after the entire patch, including undo, redo and model changes.
	if getElementType(action.element) == "ped" then
		for _, field in ipairs(action.fields) do
			if field == "model" or PedAnimations.defaults[field] ~= nil then
				ElementEdit.applyPedAnimation(action.element, true)
				break
			end
		end
	end
	-- Apply naming last so model changes cannot overwrite the restored ID.
	if to.id ~= nil then
		syncID(action.element, to.id)
		if to.id == "" then to.id = getElementID(action.element) end
		if (forward and action.newAutoID) or (not forward and action.autoID) then
			setElementData(action.element, "me:autoID", true)
		end
	end
	if history.selected[action.element] then history.beginMovement(action.element) end
	return true
end

local function validProperty(field, value)
	if not ElementEdit.isPropertyName(field) then return false end
	if field == "position" then return ElementEdit.isVector(value) end
	if field == "rotation" then return finite(value) or ElementEdit.isVector(value) end
	if field == "id" then return type(value) == "string" end
	return true
end

local function previousValue(element, field)
	if field == "position" then return {edf.edfGetElementPosition(element)} end
	if field == "rotation" then return {edf.edfGetElementRotation(element)} end
	if field == "scale" then return edf.edfGetElementScale(element) end
	if field == "alpha" then return edf.edfGetElementAlpha(element) end
	if field == "interior" then return edf.edfGetElementInterior(element) end
	if field == "dimension" then return getElementData(element, "me:dimension") or 0 end
	if field == "parent" then return getElementData(element, "me:parent") or nil end
	if field == "id" then return getElementID(element) end
	local value = edf.edfGetElementProperty(element, field)
	if type(value) == "table" and field:match("^color[1-4]$") and getElementType(element) == "vehicle" then
		return string.format("#%02X%02X%02X", unpack(value))
	end
	return value
end

-- Live GUI previews supply the original values. A direct server edit can
-- omit them and capture the current values before applying the patch.
function ElementEdit.setProperties(player, element, values, previous)
	if not ElementEdit.canEdit(player, "properties", element) then return false end
	if type(values) ~= "table" or (previous ~= nil and type(previous) ~= "table") then return false end

	if getElementType(element) == "editorColPolygon" then
		if not validatePolygonHeights(element, values) then return false end
		if values.points ~= nil or (previous and previous.points ~= nil) then
			if not Polygon.decode(values.points) then return false end
			if previous then previous.points = getElementData(element, "points", false) end
		end
	end
	local animation
	if getElementType(element) == "ped" then
		for key in pairs(PedAnimations.defaults) do
			if previous and previous[key] ~= nil and values[key] == nil then return false end
			if values[key] ~= nil and not animation then
				animation = PedAnimations.read(element, values)
				if not animation then return false end
			end
		end
	end
	local fields, before, after = {}, {}, {}
	for field, value in pairs(values) do
		if not validProperty(field, value) then return false end
		local old
		local transform = field == "position" or field == "rotation"
		if animation and animation[field] ~= nil then
			value = animation[field]
			old = getElementData(element, field, false) or PedAnimations.defaults[field]
		elseif (field == "upgrades" and getElementType(element) == "vehicle")
			or (field == "amount" and getElementType(element) == "pickup") then
			old = previousValue(element, field)
			if not old then return false end
		elseif previous and field ~= "id" and (not transform or previous[field] ~= nil) then
			old = previous[field]
		else
			old = previousValue(element, field)
		end
		if transform and not validProperty(field, old) then return false end
		local sameVector = transform and type(old) == "table" and type(value) == "table"
			and old[1] == value[1] and old[2] == value[2] and old[3] == value[3]
		if old ~= value and not sameVector then
			if field ~= "id" then table.insert(fields, field) end
			before[field], after[field] = old, value
		end
	end
	for field, value in pairs(previous or {}) do
		if not validProperty(field, value) then return false end
		if values[field] == nil then
			if field == "position" or field == "rotation" then return false end
			if field == "id" then
				before.id, after.id = getElementID(element), ""
			else
				table.insert(fields, field)
				before[field] = value
			end
		end
	end
	if #fields == 0 and after.id == nil then return true end

	-- Changing a model resets upgrades. Pickup amounts depend on the type.
	for index, field in ipairs(fields) do
		if field == "model" or field == "type" then
			fields[1], fields[index] = field, fields[1]
			break
		end
	end
	local dependent
	if fields[1] == "model" and getElementType(element) == "vehicle" then
		dependent = "upgrades"
	elseif fields[1] == "type" and getElementType(element) == "pickup" then
		dependent = "amount"
	end
	if dependent then
		before[dependent] = before[dependent] or previousValue(element, dependent)
		if not before[dependent] then return false end
		for index, field in ipairs(fields) do
			if field == dependent then table.remove(fields, index) break end
		end
		table.insert(fields, 2, dependent)
	end
	-- Generate a name once per edit and keep both exact IDs for history.
	local autoID = getElementData(element, "me:autoID")
	if autoID and after.id == nil and ElementEdit.affectsID(element, fields) then
		before.id, after.id = getElementID(element), ""
	end
	local action = {
		kind = "properties", element = element, apply = apply, dependent = dependent,
		autoID = autoID, newAutoID = after.id == "",
		before = before, after = after, fields = fields,
	}
	history.finishMovement(element, player, true)
	if not apply(action, true) then return false end
	history.record(action)
	return true
end
