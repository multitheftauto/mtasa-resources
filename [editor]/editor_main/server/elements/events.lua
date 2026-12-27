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

addEventHandler("syncProperties", root, function(before, after, element)
	if not client or type(before) ~= "table" then return end
	local selected = ElementEdit.selection(client)
	if not selected then return end
	if element then
		if element ~= selected then return end
	elseif source ~= selected and edf.edfGetParent(source) ~= selected then
		return
	end
	ElementEdit.setProperties(client, selected, after, before)
end)
