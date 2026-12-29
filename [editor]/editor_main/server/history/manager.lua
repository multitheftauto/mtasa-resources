local history = EditorState.history
local undoStack, redoStack = {}, {}
local replaying = false

-- Only the action that hid an element owns its eventual destruction.
local function discard(action)
	if action.actions then
		for _, child in ipairs(action.actions) do discard(child) end
	elseif action.hidden and isElement(action.element) then
		history.discarding = action.element
		destroyElement(action.element)
		history.discarding = nil
	end
end

local function clear(stack)
	while #stack > 0 do
		discard(table.remove(stack))
	end
end

function resetEditorHistory()
	ElementEdit.resetGroups()
	clear(undoStack)
	clear(redoStack)
	history.selected = {}
	history.justCreated = {}
end

-- Actions supply kind, element and apply(action, forward). Only a successful
-- apply moves the action between stacks.
local collecting

function history.record(action)
	if replaying or not isElement(action.element) then return end
	if collecting then
		table.insert(collecting, action)
		return
	end
	clear(redoStack)
	table.insert(undoStack, action)
end

-- Reverse creation/deletion order on undo so EDF references are restored in order.
local function applyGroup(group, forward)
	local actions, batch = group.actions, {}
	local first, last, step = 1, #actions, 1
	if not forward then first, last, step = last, first, -1 end
	for i = first, last, step do
		local action = actions[i]
		local ok, applied = pcall(action.apply, action, forward, batch)
		if not ok or not applied then
			local rollback = {}
			for j = i - step, first, -step do actions[j]:apply(not forward, rollback) end
			if not ok then outputDebugString(tostring(applied), 1) end
			return false
		end
	end
	return true
end

function history.batch(callback, placement)
	if collecting or replaying then return false end
	local actions = {}
	collecting = actions
	local ok, result = pcall(callback)
	collecting = nil
	local group = {actions = actions, apply = applyGroup}
	if not ok or not result then
		replaying = true
		applyGroup(group, false)
		replaying = false
		discard(group)
		if not ok then outputDebugString(tostring(result), 1) end
		return false
	end
	-- A clone action already owns its first placement. Keep its rollback until all moves succeed.
	if #actions > 0 and not placement then
		group.element = actions[1].element
		history.record(group)
	end
	return true
end

local function valid(action)
	for _, child in ipairs(action.actions or {action}) do
		if not isElement(child.element) then return false end
	end
	return true
end

local function replay(player, from, to, forward)
	if replaying or collecting or isEditorOpeningResource() or isEditorSaving() or EditorState.map.testPhase then
		return false
	end
	while #from > 0 and not valid(from[#from]) do
		discard(table.remove(from))
	end
	local action = from[#from]
	if not action then return false end

	for _, child in ipairs(action.actions or {action}) do
		local kind = child.kind
		if not forward then
			if kind == "create" then kind = "delete"
			elseif kind == "delete" then kind = "create" end
		end
		if not ElementEdit.allowed(player, kind, child.element) then
			editor_gui.outputMessage("You don't have permission to perform this edit.", player, 255, 0, 0)
			return false
		end
		if getElementData(child.element, "me:locked") then return false end
	end

	replaying = true
	local ok, applied = pcall(action.apply, action, forward)
	replaying = false
	if not ok then
		outputDebugString("History replay failed: " .. tostring(applied), 1)
		return false
	end
	if not applied then return false end
	table.insert(to, table.remove(from))
	return true
end

function undo(player)
	return replay(client or player, undoStack, redoStack, false)
end

function redo(player)
	return replay(client or player, redoStack, undoStack, true)
end

addCommandHandler("undo", undo)
addCommandHandler("redo", redo)
addEventHandler("doUndo", root, undo)
addEventHandler("doRedo", root, redo)
