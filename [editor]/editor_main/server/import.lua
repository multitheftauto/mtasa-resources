function import ( resource, cmd, resourceString )
	local player = isElement(resource) and getElementType(resource) == "player" and resource or nil
	if player and cmd == "import" and not resourceString then return false end
	if type(resource) == "string" then
		resource = getResourceFromName(resource)
	end
	if type(resourceString) == "string" then
		resource = getResourceFromName(resourceString)
	end
	if not resource then
		outputDebugString("editor: Bad argument to 'import'",0,255,255,255)
		return false
	end

	local rootElement
	if isElement(resource) then
		rootElement = resource
	else
		for k,v in pairs(getResources()) do
			if v == resource then
				rootElement = getResourceRootElement(resource)
				break
			end
		end
	end
	if not rootElement then
		return false
	end

	if not ElementEdit.canEdit(player, "create") then return false end

	-- An extended EDF can declare the same type as its base. Clone each owner once.
	local definitions = EditorState.definitions.loaded
	local byType = {}
	for resource, definition in pairs(definitions) do
		for kind in pairs(definition.elements) do
			byType[kind] = byType[kind] or resource
		end
	end
	local success = true
	for kind, fallback in pairs(byType) do
		for _, element in ipairs(getElementsByType(kind, rootElement)) do
			if not getElementData(element, "edf:rep", false) and not getElementData(element, "me:hidden", false) then
				local creator = edf.edfGetCreatorResource(element)
				if not definitions[creator] or not definitions[creator].elements[kind] then creator = fallback end
				if not ElementEdit.importElement(player, element, creator) then success = false end
			end
		end
	end
	return success
end
addCommandHandler("import",import)

