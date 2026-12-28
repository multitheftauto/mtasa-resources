local history = EditorState.history

-- Read live links, including those loaded from a map or set by EDF scripts.
local function detachReferences(action, resource, kind, name)
	for _, owner in ipairs(getElementsByType(kind, EditorState.map.container)) do
		if getElementData(owner, name, false) == action.element and not getElementData(owner, "me:hidden", false)
			and edf.edfGetCreatorResource(owner) == resource then
			table.insert(action.references, {owner, name})
			edf.edfSetElementProperty(owner, name, nil)
		end
	end
end

local function hide(action)
	local element = action.element
	if not edf.edfSetElementDimension(element, getWorkingDimension() + 1) then return false end
	action.hidden = true
	history.selected[element] = nil
	history.justCreated[element] = nil
	action.children = {}
	-- Map parents are logical links between direct children of the container.
	for _, child in ipairs(getElementChildren(EditorState.map.container)) do
		if getElementData(child, "me:parent", false) == element then
			table.insert(action.children, child)
			setElementData(child, "me:parent", nil)
		end
	end
	-- Let EDF scripts splice links before clearing any remaining references.
	setElementData(element, "me:hidden", true, false)
	triggerEvent("onElementDestroy", element, true)
	action.references = {}
	for resource, definition in pairs(EditorState.definitions.loaded) do
		for kind, schema in pairs(definition.elements) do
			for name, field in pairs(schema.data) do
				if field.datatype == "element" then detachReferences(action, resource, kind, name) end
			end
		end
	end
	-- Release the name so an earlier rename can be undone without a duplicate ID.
	action.id = getElementID(element)
	if action.id and action.id ~= "" then setElementID(element, "") end
	triggerClientEvent(root, "onClientElementDestroyed", element)
	return true
end

local function show(action)
	local element = action.element
	if action.id and action.id ~= "" and getElementByID(action.id) then return false end
	if not edf.edfSetElementDimension(element, getWorkingDimension()) then return false end
	if action.id and action.id ~= "" then setElementID(element, action.id) end
	action.hidden = false
	removeElementData(element, "me:hidden")
	for _, child in ipairs(action.children) do
		if isElement(child) then setElementData(child, "me:parent", element) end
	end
	for _, reference in ipairs(action.references) do
		local owner, property = unpack(reference)
		if isElement(owner) then edf.edfSetElementProperty(owner, property, element) end
	end
	action.children, action.references = nil, nil
	triggerEvent("onElementCreate", element, true)
	triggerClientEvent(root, "onClientElementCreate", element)
	return true
end

local function apply(action, forward)
	if forward == (action.kind == "create") then return show(action) end
	return hide(action)
end

function history.created(element, placing)
	history.justCreated[element] = placing or nil
	history.record({ kind = "create", element = element, apply = apply })
end

function history.delete(element)
	local action = { kind = "delete", element = element, apply = apply }
	if not hide(action) then return false end
	history.record(action)
	return true
end
