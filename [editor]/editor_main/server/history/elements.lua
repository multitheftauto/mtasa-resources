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

-- Build once for each group hide, including redo and undo of a clone.
-- EDF property references below stay live because destroy handlers can splice them.
local function childrenOf(element, batch)
	if not batch then return getElementChildren(EditorState.map.container) end
	if not batch.children then
		batch.children = {}
		for _, child in ipairs(getElementChildren(EditorState.map.container)) do
			local parent = getElementData(child, "me:parent", false)
			if parent then
				local children = batch.children[parent] or {}
				children[#children + 1] = child
				batch.children[parent] = children
			end
		end
	end
	return batch.children[element] or {}
end

local function hide(action, batch)
	local element = action.element
	if not edf.edfSetElementDimension(element, getWorkingDimension() + 1) then return false end
	action.hidden = true
	history.selected[element] = nil
	history.justCreated[element] = nil
	action.children = {}
	-- Map parents are logical links between direct children of the container.
	for _, child in ipairs(childrenOf(element, batch)) do
		if isElement(child) and getElementData(child, "me:parent", false) == element then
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

function history.restoreLinks(action, element)
	for _, child in ipairs(action.children) do
		if isElement(child) then setElementData(child, "me:parent", element) end
	end
	for _, reference in ipairs(action.references) do
		local owner, property = unpack(reference)
		if isElement(owner) then edf.edfSetElementProperty(owner, property, element) end
	end
end

local function show(action)
	local element = action.element
	if action.id and action.id ~= "" and getElementByID(action.id) then return false end
	if not edf.edfSetElementDimension(element, getWorkingDimension()) then return false end
	if action.id and action.id ~= "" then setElementID(element, action.id) end
	action.hidden = false
	removeElementData(element, "me:hidden")
	history.restoreLinks(action, element)
	action.children, action.references = nil, nil
	triggerEvent("onElementCreate", element, true)
	triggerClientEvent(root, "onClientElementCreate", element)
	return true
end

local function apply(action, forward, batch)
	if forward == (action.kind == "create") then return show(action) end
	return hide(action, batch)
end

function history.created(element, placing)
	history.justCreated[element] = placing or nil
	history.record({ kind = "create", element = element, apply = apply })
end

function history.delete(element, batch)
	local action = { kind = "delete", element = element, apply = apply }
	if not hide(action, batch) then return false end
	history.record(action)
	return true, action
end
