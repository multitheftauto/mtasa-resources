local groups, pendingCopies = {}, {}
local history = EditorState.history

function ElementEdit.releaseGroup(player, notify)
	local group = groups[player]
	if not group then return end
	groups[player] = nil
	for _, element in ipairs(group.elements) do
		if isElement(element) and getElementData(element, "me:locked") == player then
			setElementData(element, "me:locked", false)
		end
	end
	if notify then triggerClientEvent(player, "editor:groupRejected", resourceRoot, group.id) end
end

function ElementEdit.resetGroups()
	pendingCopies = {}
	for player in pairs(groups) do ElementEdit.releaseGroup(player, true) end
end

addEventHandler("onPlayerQuit", root, function()
	pendingCopies[source] = nil
	ElementEdit.releaseGroup(source)
end)
addEventHandler("onElementDestroy", root, function()
	local owner = getElementData(source, "me:locked", false)
	if owner and groups[owner] and groups[owner].lookup[source] then
		ElementEdit.releaseGroup(owner, true)
	end
end)

function ElementEdit.selectGroup(player, id, elements)
	if type(elements) ~= "table" or #elements < 2 or #elements > 500 then return false end
	local lookup = {}
	for i = 1, #elements do
		local element = elements[i]
		if not isElement(element) or lookup[element] or not ElementEdit.canEdit(player, "select", element) then return false end
		-- Preserve the pre-preview transform just as single selections do.
		lookup[element] = history.captureMovement(element)
	end
	local single = ElementEdit.selection(player)
	if single then ElementEdit.drop(player, single) end
	ElementEdit.releaseGroup(player)
	local copies = pendingCopies[player]
	pendingCopies[player] = nil
	local placement = copies and copies.nextId == id and #copies == #elements
	if placement then
		for _, copy in ipairs(copies) do
			if not lookup[copy] then placement = false break end
		end
	end
	groups[player] = {id = id, elements = elements, lookup = lookup, placement = placement}
	for _, element in ipairs(elements) do setElementData(element, "me:locked", player) end
	return true
end

local function validProperties(elements, values)
	if type(values) ~= "table" or not next(values) then return false end
	local fields = GroupFields.common(elements, values.model)
	for name, value in pairs(values) do
		if not GroupFields.valid(name, fields[name], value) then return false end
	end
	return true
end

function ElementEdit.finishGroup(player, id, changes, operation, properties)
	local group = groups[player]
	if not group or group.id ~= id then return operation == "cancel" end
	local elements = group.elements
	for _, element in ipairs(elements) do
		if not isElement(element) or getElementData(element, "me:locked") ~= player then
			ElementEdit.releaseGroup(player)
			return false
		end
	end
	ElementEdit.releaseGroup(player)
	if operation == "cancel" then return true end
	if type(changes) ~= "table" then return false end
	local hasChanges = next(changes) ~= nil
	if hasChanges and #changes ~= #elements then return false end
	local kind = operation == "delete" and "delete" or operation == "clone" and "create" or "select"
	if operation == "properties" then
		if not validProperties(elements, properties) then return false end
		kind = "properties"
	end
	local moving = false
	for i, element in ipairs(elements) do
		if hasChanges then
			if type(changes[i]) ~= "table" then return false end
			if next(changes[i]) then moving = true end
		end
		if not ElementEdit.canEdit(player, kind, element) then return false end
	end
	if moving then
		for _, element in ipairs(elements) do
			if not ElementEdit.canEdit(player, "move", element) then return false end
		end
		if not history.batch(function()
			for i, element in ipairs(elements) do
				if next(changes[i]) and not ElementEdit.move(player, element, changes[i], group.lookup[element]) then return false end
			end
			return true
		end, group.placement) then return false end
		triggerClientEvent(player, "editor:groupMoved", resourceRoot, id)
	end
	if operation == "properties" then
		-- Read each element's original values on the server, including mixed fields.
		return history.batch(function()
			for _, element in ipairs(elements) do
				if not ElementEdit.setProperties(player, element, properties) then return false end
			end
			return true
		end)
	end
	if operation == "delete" or operation == "clone" then
		local copies, batch = {}, {}
		if not history.batch(function()
			for i, element in ipairs(elements) do
				if operation == "delete" then
					if not ElementEdit.delete(player, element, batch) then return false end
				else
					copies[i] = ElementEdit.clone(player, element)
					if not copies[i] then return false end
				end
			end
			return true
		end) then return false end
		if operation == "clone" then
			pendingCopies[player] = {unpack(copies)}
			pendingCopies[player].nextId = id + 1
			triggerClientEvent(player, "editor:groupCloned", resourceRoot, id, copies)
		end
	end
	return true
end
