-- Server editing API. Pass the acting player explicitly, including from commands.
ElementEdit = {}
local history = EditorState.history
local selected = {}

local permissions = {
	create = { "createElement" },
	delete = { "deleteElement", "deleteOtherElement" },
	move = { "moveElement", "moveOtherElement" },
	properties = { "editElementProperties", "editOtherElementProperties" },
}

function ElementEdit.allowed(player, kind, element)
	if not player then return true end
	local rules = permissions[kind]
	if not rules then return false end
	return isPlayerAllowedToDoEditorAction(player, rules[1])
		and (not rules[2] or player == edf.edfGetCreatorClient(element)
			or isPlayerAllowedToDoEditorAction(player, rules[2]))
end

function ElementEdit.canEdit(player, kind, element)
	if element ~= nil then
		if not isElement(element) or getElementParent(element) ~= EditorState.map.container
			or getElementDimension(element) ~= getWorkingDimension() then return false end
		local owner = getElementData(element, "me:locked")
		if owner and owner ~= player then return false end
	elseif kind ~= "create" then
		return false
	end
	if kind ~= "select" and not ElementEdit.allowed(player, kind, element) then
		editor_gui.outputMessage("You don't have permission to perform this edit.", player, 255, 0, 0)
		return false
	end
	return true
end

function ElementEdit.selection(player)
	local element = selected[player]
	if isElement(element) and getElementData(element, "me:locked") == player then return element end
end

function ElementEdit.isPropertyName(name)
	return type(name) == "string" and not name:match("^me:") and not name:match("^edf:")
end

local function release(player)
	local element = ElementEdit.selection(player)
	selected[player] = nil
	if element then setElementData(element, "me:locked", false) end
end

function ElementEdit.select(player, element)
	if not player or not ElementEdit.canEdit(player, "select", element) then return false end
	ElementEdit.releaseGroup(player, true)
	local previous = ElementEdit.selection(player)
	if previous == element and history.selected[element] then return true end
	if previous then ElementEdit.drop(player, previous) end
	selected[player] = element
	setElementData(element, "me:locked", player)
	history.beginMovement(element)
	return true
end

function ElementEdit.drop(player, element, changes, releaseLock)
	if not element or ElementEdit.selection(player) ~= element then return false end
	local ok = true
	if changes ~= nil and (type(changes) ~= "table" or next(changes)) then
		ok = ElementEdit.move(player, element, changes)
	end
	history.finishMovement(element, player)
	-- A delete request immediately follows a drop with releaseLock=false.
	if releaseLock ~= false then release(player) end
	return ok
end

function ElementEdit.delete(player, element, batch)
	local allowed = ElementEdit.canEdit(player, "delete", element)
	if element and ElementEdit.selection(player) == element then
		ElementEdit.drop(player, element)
	end
	if not allowed then return false end
	if not history.delete(element, batch) then
		if player then editor_gui.outputMessage("Unable to delete this element.", player, 255, 0, 0) end
		return false
	end
	outputConsole("Deleted '" .. getElementType(element) .. "'.")
	return true
end

addEventHandler("onPlayerQuit", root, function()
	local element = ElementEdit.selection(source)
	if element then ElementEdit.drop(source, element) end
	selected[source] = nil
	for pending, creator in pairs(history.justCreated) do
		if creator == source then history.justCreated[pending] = nil end
	end
end)
