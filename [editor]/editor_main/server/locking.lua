local locked = {}

function getLockedElement(client)
	return locked[client]
end

function setLockedElement(client, element)
	if isElement(getLockedElement(client)) then
		setElementData(locked[client], "me:locked", false)
	end
	if element then
		setElementData(element, "me:locked", client)
		locked[client] = element
	else
		locked[client] = nil
	end
end

addEventHandler("onElementSelect", root, function()
	if not client or getElementParent(source) ~= EditorState.map.container then return end
	local owner = getElementData(source, "me:locked")
	if owner and owner ~= client then return end
	setLockedElement(client, source)
	EditorState.history.beginMovement(source)
end)

addEventHandler("onPlayerQuit", root, function()
	setLockedElement(source, nil)
end)
