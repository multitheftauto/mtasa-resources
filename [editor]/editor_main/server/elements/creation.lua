local WAIT_LOAD_INTERVAL = 100 --ms

function ElementEdit.makeStatic(element)
	if getElementType(element) == "vehicle" then
		triggerClientEvent(root, "doSetVehicleStatic", element)
	elseif getElementType(element) == "ped" then
		triggerClientEvent(root, "doSetPedStatic", element)
	else
		for i, child in ipairs(getElementChildren(element)) do
			ElementEdit.makeStatic(child)
		end
	end
end

local function register(element, player, options, created)
	options = options or {}
	if not setElementParent(element, EditorState.map.container) or not edf.edfSetElementDimension(element, getWorkingDimension()) then
		destroyElement(element)
		return false
	end
	-- A clone must never inherit a live selection lock.
	if getElementData(element, "me:locked") then setElementData(element, "me:locked", false) end
	ElementEdit.makeStatic(element)
	assignID(element)
	local placing = options.attach and player
	EditorState.history.created(element, placing)
	if placing then
		setTimer(function()
			local history = EditorState.history
			if history.justCreated[element] ~= player or history.selected[element] then return end
			if not isElement(player) or not ElementEdit.canEdit(player, "select", element) then
				history.justCreated[element] = nil
				return
			end
			triggerClientEvent(player, "doSelectElement", element, options.submode or 1, options.shortcut, created == true)
		end, WAIT_LOAD_INTERVAL, 1)
	end
	triggerEvent("onElementCreate", element)
	triggerClientEvent(root, "onClientElementCreate", element)
	return element
end

function ElementEdit.create(player, elementType, resourceName, parameters, options)
	if not player or not ElementEdit.canEdit(player, "create") then return false end
	if type(elementType) ~= "string" or type(resourceName) ~= "string" then return false end
	if parameters and type(parameters) ~= "table" then return false end
	if elementType == "water" and parameters and parameters.waterPoints ~= nil then
		if not ElementEdit.isVector(parameters.position) then return false end
		local _, corners, x, y = Polygon.waterCorners(parameters.waterPoints)
		local z = parameters.position[3]
		if not corners or math.abs(z) > 3.402823466e38 then return false end
		parameters.position = {x, y, z}
		local vertices = {}
		for i, p in ipairs(corners) do
			vertices[3*i-2], vertices[3*i-1], vertices[3*i] = p.x, p.y, z
		end
		parameters.waterPoints = vertices
	end
	if elementType == "editorColPolygon" then
		if not Polygon.decode(parameters and parameters.points) or not validatePolygonHeights(nil, parameters) then return false end
	end
	if parameters then
		for field in pairs(parameters) do
			if not ElementEdit.isPropertyName(field) then return false end
		end
	end
	local resource = getResourceFromName(resourceName)
	local definition = EditorState.definitions.loaded[resource]
	if not definition or not definition.elements[elementType] then return false end

	local element = edf.edfCreateElement(elementType, player, resource, parameters or {}, true)
	if not element then
		outputDebugString("Failed to create '" .. elementType .. "' from '" .. resourceName .. "'")
		return false
	end
	outputConsole("Created '" .. elementType .. ":" .. tostring(element) .. "' from '" .. resourceName .. "'")
	return register(element, player, options, true)
end

local function clone(player, element, options, resource)
	if options and options.rotation and not ElementEdit.isVector(options.rotation) then return false end
	local copy = edf.edfCloneElement(element, true, resource)
	if not copy then
		outputDebugString("Failed to clone '" .. getElementType(element) .. "'")
		return false
	end
	if player then edf.edfSetCreatorClient(copy, player) end
	if options and options.rotation then
		local r = options.rotation
		if not edf.edfSetElementRotation(copy, r[1], r[2], r[3]) then
			destroyElement(copy)
			return false
		end
	end
	outputConsole("Cloned '" .. getElementType(element) .. "'.")
	return register(copy, player, options)
end

function ElementEdit.clone(player, element, options)
	if not element or not ElementEdit.canEdit(player, "create", element) then return false end
	return clone(player, element, options)
end

-- Imports can originate outside the map. Only the server chooses their EDF.
function ElementEdit.importElement(player, element, resource)
	if not ElementEdit.canEdit(player, "create") or not isElement(element) then return false end
	local definition = EditorState.definitions.loaded[resource]
	if not definition or not definition.elements[getElementType(element)] then return false end
	return clone(player, element, nil, resource)
end
