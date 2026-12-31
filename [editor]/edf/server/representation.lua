local edf = EDFServer.definitions
local createdRepresentations = EDFServer.representations
local constructors = EDFServer.constructors
local convert = EDFProperties.convert
local DUMMY_ID = 3045

local function checkElementData(element, key, field)
	if key == "position" or key == "rotation" then return false end
	local raw = getElementData(element, key)
	if getElementType(element) == "building" then
		if key == "model" then return getElementModel(element) end
		if key == "collisions" and not raw then raw = tostring(getElementCollisionsEnabled(element)) end
	end
	-- Older maps can contain signed water sizes. Use the live vertices.
	if (key == "shallow" or key == "sizeX" or key == "sizeY") and getElementType(element) == "water" then
		raw = edfGetElementProperty(element, key)
	end
	local value = field.default
	if raw or (field.datatype == "boolean" and getAllElementData(element)[key] == false) then
		local datatype = convert[field.datatype] and field.datatype or "string"
		local converted = convert[datatype](raw, field.validvalues)
		if converted == nil then
			outputDebugString("Attribute '"..key.."' has an invalid type in element '"..getElementType(element).."': should be '"..datatype.."'.", 2)
		else
			value = converted
		end
	end
	if value ~= nil then
		setElementData(element, key, value)
		return value
	end
	if not field.required then return false end
	outputDebugString("Attribute '"..key.."' missing in element '"..getElementType(element).."'.", 1)
	return nil
end

local function applyAppearance(element, data)
	setElementInterior(element, data.interior)
	setElementDimension(element, data.dimension)
	setElementAlpha(element, data.alpha)
end

local function createDummy(element, resource, children, data)
	local pos, rot = data.position, data.rotation
	local dummy = createObject(DUMMY_ID, pos[1], pos[2], pos[3], rot[1], rot[2], rot[3])
	if not dummy then return false end
	-- Match the rotation order used when saving vehicle representations.
	for _, child in ipairs(children) do
		if child.type == "vehicle" then
			setElementData(dummy, "edf:rotationOrder", "ZYX")
			setElementRotation(dummy, rot[1], rot[2], rot[3], "ZYX")
			break
		end
	end
	applyAppearance(dummy, data)
	setElementParent(dummy, element)
	setElementData(dummy, "edf:rep", true)
	setElementData(dummy, "edf:dummy", true)
	setElementData(element, "edf:handle", dummy)
	table.insert(createdRepresentations[resource], dummy)
	triggerClientEvent("hideDummy", dummy)
	return dummy
end

local function inheritedKey(value)
	if type(value) == "string" and value:sub(1, 1) == "!" and value:sub(-1) == "!" then
		return value:sub(2, -2)
	end
end

local function resolveChildData(child, parent, inherited)
	local data = {}
	for key, value in pairs(child.data) do
		local name = inheritedKey(value)
		if name then
			inherited[name] = key
			data[key] = parent[name]
		elseif key == "position" or key == "rotation" then
			local coords = {}
			for i, offset in ipairs(value) do coords[i] = offset + parent[key][i] end
			data[key] = coords
		else
			data[key] = value
		end
	end
	return data
end

local function createNestedChild(kind, resource, data, restricted, replacing, parentData)
	local nested = createElement(kind)
	if not nested then return false end
	applyAppearance(nested, parentData)
	for key, value in pairs(data) do
		if key == "position" or key == "rotation" then
			edfStoreXYZ(nested, key == "position" and "pos" or "rot", unpack(value))
		else
			setElementData(nested, key, value)
		end
	end
	local component = edfRepresentElement(nested, resource, data, true, restricted, replacing)
	if not component then destroyElement(nested) end
	return component
end

local function countActive(kind, parent)
	local count = 0
	for _, element in ipairs(getElementsByType(kind, parent or root)) do
		if not getElementData(element, "me:hidden") then count = count + 1 end
	end
	return count
end

function edfRepresentElement(theElement, resource, parentData, editorMode, restricted, replacing)
	local elementType = getElementType(theElement)

	local elementDefinition = edf[resource].elements[elementType]

	if not elementDefinition then
		outputDebugString('No definition for ' .. elementType)
		return false
	end

	setElementData ( theElement, "edf:creatorResource", getResourceName(resource) )

	local limit = elementDefinition.limit
	-- Staged loads keep the previous map alive until the replacement succeeds.
	if limit and replacing then limit = limit + countActive(elementType, replacing) end
	if limit and countActive(elementType) > limit then
		outputDebugString("'"..elementType.."' limit exceeded, not representing.",2)
		return false
	end

	parentData = parentData or {}
	for dataField, dataDefinition in pairs(elementDefinition.data) do
		local checkedData = checkElementData(theElement, dataField, dataDefinition)
		if checkedData == nil then
			outputDebugString('Failed validation for ' .. elementType .. '!' .. dataField)
			return false
		end

		parentData[dataField] = checkedData
	end

	if elementType == "building" and editorMode then
		-- Keep the saved flag in EDF data but allow picking the model in the editor.
		setElementCollisionsEnabled(theElement, true)
	end
	if elementType == "marker" then
		edfSetMarkerTarget(theElement, parentData.target)
		edfApplyMarkerTargetArrowProperties(theElement, parentData.targetcolor, parentData.targetsize)
	end

	parentData.position = { edfGetElementPosition(theElement) }
	parentData.rotation = { edfGetElementRotation(theElement) }
	if elementDefinition.data.scale then
		parentData.scale = edfGetElementScale(theElement)
	else
		parentData.scale = nil
	end
	parentData.dimension = edfGetElementDimension(theElement)
	parentData.interior = edfGetElementInterior(theElement)
	parentData.alpha = edfGetElementAlpha(theElement)

	applyAppearance(theElement, parentData)

	local children = elementDefinition.children
	if #children == 0 then return theElement end
	local dummy
	if elementDefinition.glued or editorMode then
		dummy = createDummy(theElement, resource, children, parentData)
		if not dummy then return false end
	end
	if not editorMode then return theElement end

	restricted = restricted or {}
	restricted[elementType] = true
	for _, child in ipairs(children) do
		local component, handle
		local inherited = {}
		local data = resolveChildData(child, parentData, inherited)
		if constructors[child.type] then
			component = constructors[child.type](data)
			if component then applyAppearance(component, parentData) end
			handle = component
		elseif restricted[child.type] then
			outputDebugString("Circular inclusion in element '"..elementType.."': you can't include the type '"..child.type.."' again.", 2)
		else
			component = createNestedChild(child.type, resource, data, restricted, replacing, parentData)
			if component then handle = edfGetHandle(component) end
		end
		if component then
			setElementData(component, "edf:inherited", inherited)
			setElementParent(component, theElement)
			setElementData(component, "edf:rep", true)
			local x, y, z = unpack(child.data.position or {0, 0, 0})
			local rx, ry, rz = unpack(child.data.rotation or {0, 0, 0})
			if handle then attachElements(handle, dummy, x, y, z, rx, ry, rz) end
			table.insert(createdRepresentations[resource], component)
		end
	end
	restricted[elementType] = nil
	return theElement
end

--Updates an [element]'s visual representation according to element data changes
function edfUpdateRepresentation(theElement, resource, editorMode)
	if not edf[resource] then
		return false
	end
	for i, child in ipairs(getElementChildren(theElement)) do
		--destroy all reps
		if edfGetParent(child) == theElement then
			destroyElement(child)
		end
	end
	--represent it again
	edfRepresentElement(theElement, resource, false, editorMode)
end
