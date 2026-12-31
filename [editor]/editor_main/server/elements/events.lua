-- Keep the existing client protocol here. Server features call ElementEdit directly.
addEventHandler("doCreateElement", root, function(kind, resource, parameters, attach, shortcut)
	if not client then return end
	ElementEdit.create(client, kind, resource, parameters, {attach = attach, shortcut = shortcut})
end)

addEventHandler("doCloneElement", root, function(submode, _, rotation)
	if not client then return end
	ElementEdit.clone(client, source, {attach = true, submode = submode, rotation = rotation})
end)

addEventHandler("doDestroyElement", root, function(forced)
	if not client then return end
	if ElementEdit.selection(client) == source or (forced and edf.edfGetCreatorClient(source) == client) then
		ElementEdit.delete(client, source)
	end
end)

addEvent("editor:selectGroup", true)
addEventHandler("editor:selectGroup", resourceRoot, function(id, elements)
	if not client or type(id) ~= "number" then return end
	if not ElementEdit.selectGroup(client, id, elements) then
		triggerClientEvent(client, "editor:groupRejected", resourceRoot, id)
	end
end, false)

addEvent("editor:finishGroup", true)
addEventHandler("editor:finishGroup", resourceRoot, function(id, changes, operation, properties)
	if not client or type(id) ~= "number" then return end
	-- Release all locks and commit the preview before replaying history.
	if not ElementEdit.finishGroup(client, id, changes, operation, properties) then
		triggerClientEvent(client, "editor:groupRejected", resourceRoot, id)
	elseif operation == "undo" then
		undo(client)
	elseif operation == "redo" then
		redo(client)
	end
end, false)

addEventHandler("onElementSelect", root, function()
	if client then ElementEdit.select(client, source) end
end)

addEventHandler("onElementDrop", root, function(changes, releaseLock)
	if client then ElementEdit.drop(client, source, changes, releaseLock) end
end)

addEventHandler("syncMovement", root, function(changes)
	if client and ElementEdit.selection(client) == source and EditorState.history.selected[source] then
		ElementEdit.move(client, source, changes)
	end
end)

-- Merge only the edited texture names, preserving each object's other overrides.
local function applyTextures(player, selected, before, after, edit)
	if getElementType(selected) ~= "object" or type(edit) ~= "table" or type(edit.patch) ~= "table" then return end
	local model = tonumber(after.model) or getElementModel(selected)
	if edit.model ~= model then return end
	local function validName(name)
		return type(name) == "string" and #name > 0 and #name <= 32 and not name:find("[%c*?]")
	end
	local patch = {}
	for name, entry in pairs(edit.patch) do
		if not validName(name) then return end
		if entry == false then
			patch[name] = false
		else
			if type(entry) ~= "table" or not validName(entry[2]) or type(entry[1]) ~= "number"
				or entry[1] % 1 ~= 0 or entry[1] < 0 or entry[1] > 19999 then return end
			patch[name] = {entry[1], entry[2]}
		end
	end
	local function update(object, previous, values)
		local old = getElementData(object, "textureReplacements", false) or "-"
		local entries = not edit.clear and type(old) == "string" and old ~= "-" and fromJSON(old) or {}
		if type(entries) ~= "table" then return false end
		for name, entry in pairs(patch) do
			entries[name] = entry or nil
		end
		previous.textureReplacements = old
		values.textureReplacements = next(entries) and toJSON(entries, true) or "-"
		return ElementEdit.setProperties(player, object, values, previous)
	end
	return EditorState.history.batch(function()
		if not update(selected, before, after) then return false end
		if edit.matching then
			for _, object in ipairs(getElementsByType("object", EditorState.map.container)) do
				if object ~= selected and getElementModel(object) == model and ElementEdit.canEdit(player, "properties", object)
					and not update(object, {}, {}) then return false end
			end
		end
		return true
	end)
end

addEventHandler("syncProperties", root, function(before, after, element, textures, convert)
	if not client or type(before) ~= "table" then return end
	local selected = ElementEdit.selection(client)
	if not selected then return end
	if element then
		if element ~= selected then return end
	elseif source ~= selected and edf.edfGetParent(source) ~= selected then
		return
	end
	local applied
	if textures and type(after) == "table" then
		applied = applyTextures(client, selected, before, after, textures)
	else
		applied = ElementEdit.setProperties(client, selected, after, before)
	end
	if convert == true then
		ElementEdit.drop(client, selected)
		if not applied or not ElementEdit.convert(client, selected) then
			editor_gui.outputMessage("Conversion failed. The original element was kept.", client, 255, 100, 70)
		end
	end
end)
