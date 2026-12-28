local history = EditorState.history

local function detachChildren(parent, base, children)
	for _, child in ipairs(getElementChildren(base)) do
		if getElementData(child, "me:parent") == parent then
			table.insert(children, child)
			setElementData(child, "me:parent", nil)
		end
		detachChildren(parent, child, children)
	end
end

local function hide(action)
	local element = action.element
	if not edf.edfSetElementDimension(element, getWorkingDimension() + 1) then return false end
	action.hidden = true
	history.selected[element] = nil
	history.justCreated[element] = nil
	action.children = {}
	detachChildren(element, EditorState.map.container, action.children)
	-- Let EDF scripts splice links before clearing any remaining references.
	setElementData(element, "me:hidden", true, false)
	triggerEvent("onElementDestroy", element, true)
	action.references = {}
	for owner, property in pairs(getElementData(element, "me:references") or {}) do
		if isElement(owner) and edf.edfGetElementProperty(owner, property) == element then
			action.references[owner] = property
			edf.edfSetElementProperty(owner, property, nil)
		end
	end
	triggerClientEvent(root, "onClientElementDestroyed", element)
	return true
end

local function show(action)
	local element = action.element
	if not edf.edfSetElementDimension(element, getWorkingDimension()) then return false end
	action.hidden = false
	removeElementData(element, "me:hidden")
	for _, child in ipairs(action.children) do
		if isElement(child) then setElementData(child, "me:parent", element) end
	end
	for owner, property in pairs(action.references) do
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
