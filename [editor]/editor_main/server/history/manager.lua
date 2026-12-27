local history = EditorState.history
local undoStack, redoStack = {}, {}
local replaying = false

-- Only the action that hid an element owns its eventual destruction.
local function clear(stack)
	while #stack > 0 do
		local action = table.remove(stack)
		if action.hidden and isElement(action.element) then
			history.discarding = action.element
			destroyElement(action.element)
			history.discarding = nil
		end
	end
end

function resetEditorHistory()
	clear(undoStack)
	clear(redoStack)
	history.selected = {}
	history.justCreated = {}
end

-- Actions supply kind, element and apply(action, forward). Only a successful
-- apply moves the action between stacks.
function history.record(action)
	if replaying or not isElement(action.element) then return end
	clear(redoStack)
	table.insert(undoStack, action)
end

local permissions = {
	create = { "createElement" },
	delete = { "deleteElement", "deleteOtherElement" },
	move = { "moveElement", "moveOtherElement" },
	properties = { "editElementProperties", "editOtherElementProperties" },
}

function history.allowed(player, kind, element)
	if not player then return true end
	local rules = permissions[kind]
	return isPlayerAllowedToDoEditorAction(player, rules[1])
		and (not rules[2] or player == edf.edfGetCreatorClient(element)
			or isPlayerAllowedToDoEditorAction(player, rules[2]))
end

local function replay(player, from, to, forward)
	if replaying or isEditorOpeningResource() or isEditorSaving() or EditorState.map.testPhase then
		return false
	end
	while #from > 0 and not isElement(from[#from].element) do
		table.remove(from)
	end
	local action = from[#from]
	if not action then return false end

	local kind = action.kind
	if not forward then
		if kind == "create" then kind = "delete"
		elseif kind == "delete" then kind = "create" end
	end
	if not history.allowed(player, kind, action.element) then
		editor_gui.outputMessage("You don't have permission to perform this edit.", player, 255, 0, 0)
		return false
	end
	if getElementData(action.element, "me:locked") then return false end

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
