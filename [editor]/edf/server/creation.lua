local edf = EDFServer.definitions
local constructors = EDFServer.constructors
local convert = EDFProperties.convert

local function getFields(resource, kind)
	local definition = edf[resource]
	if not definition then
		outputDebugString("edfCreateElement: Resource '"..getResourceName(resource).."'s definition isn't loaded.", 1)
	elseif not definition.elements[kind] then
		outputDebugString("edfCreateElement: Resource '"..getResourceName(resource).."' doesn't define type '"..kind.."'.", 1)
	else
		return definition.elements[kind].data
	end
end

local function representCustom(element, resource, data, editorMode, cloning)
	if not element then return false end
	for key, value in pairs(data) do
		if key == "position" then
			edfSetElementPosition(element, value[1], value[2], value[3])
		elseif key == "rotation" then
			edfSetElementRotation(element, value[1], value[2], value[3], not cloning and value[4] or nil)
		elseif key == "scale" then
			edfSetElementScale(element, value)
		elseif not cloning and key == "interior" then
			-- World removal uses -1 in data, but native interiors start at zero.
			setElementInterior(element, value == -1 and 0 or value)
			setElementData(element, key, value)
		elseif not cloning and key == "dimension" then
			setElementDimension(element, value)
		elseif not cloning and key == "alpha" then
			setElementAlpha(element, value)
		else
			setElementData(element, key, value)
		end
	end
	local result = edfRepresentElement(element, resource, data, editorMode)
	if not result then destroyElement(element) end
	return result
end

local function copyNativeProperties(source, element, kind)
	if kind == "marker" then
		for _, key in ipairs({"targetcolor", "targetsize"}) do
			local value = getElementData(source, key)
			if value ~= nil then setElementData(element, key, value) end
		end
		edfSetMarkerTarget(element, getElementData(source, "target"))
		edfApplyMarkerTargetArrowProperties(element, getElementData(element, "targetcolor"), getElementData(element, "targetsize"))
	elseif kind == "vehicle" then
		if getVehicleType(element) == "Train" then setTrainDerailed(element, true) end
		setVehiclePaintjob(element, getVehiclePaintjob(source))
	elseif kind == "object" then
		if isElementDoubleSided(source) then setElementDoubleSided(element, true) end
		setObjectScale(element, getObjectScale(source))
	end
end

local function buildElement(kind, resource, client, data, editorMode, source)
	local fields = getFields(resource, kind)
	if not fields then return false end
	if source then
		data.position = {edfGetElementPosition(source)}
		data.rotation = {edfGetElementRotation(source)}
		if fields.scale then data.scale = edfGetElementScale(source) end
		data.interior = edfGetElementInterior(source)
		data.dimension = edfGetElementDimension(source)
		data.alpha = edfGetElementAlpha(source)
	end
	data.position = data.position or {0, 0, 0}
	data.rotation = data.rotation or {0, 0, 0}
	data.scale = fields.scale and (data.scale or 1) or nil
	data.interior = data.interior or 0
	data.dimension = data.dimension or 0
	data.alpha = data.alpha or 255

	local element
	if constructors[kind] then
		local values = not source and {}
		for key, field in pairs(fields) do
			local converter = convert[field.datatype]
			if converter and (source or data[key] ~= nil) then data[key] = converter(data[key]) end
			if values then values[key] = data[key] or field.default end
		end
		if source then
			element = cloneElement(source)
			if not element then return false end
			copyNativeProperties(source, element, kind)
		else
			element = constructors[kind](values)
			if not element then return false end
		end
		setElementInterior(element, data.interior)
		setElementDimension(element, data.dimension)
		setElementAlpha(element, data.alpha)
		if not source then
			for key, value in pairs(data) do
				if not fields[key] then setElementData(element, key, value) end
			end
		end
	else
		if source then
			element = cloneElement(source)
		else
			element = createElement(kind)
		end
		element = representCustom(element, resource, data, editorMode, source)
		if not element then return false end
	end
	edfSetCreatorResource(element, resource)
	edfSetCreatorClient(element, client)
	return element
end

function edfCreateElement(kind, client, resource, data, editorMode)
	if not isElement(client) or getElementType(client) ~= "player" then
		outputDebugString("edfCreateElement: Non-existing creator specified", 1)
		return false
	end
	return buildElement(kind, resource, client, data or {}, editorMode)
end

function edfCloneElement(element, editorMode, definitionResource)
	if not isElement(element) then
		outputDebugString("edfCloneElement: Invalid element specified.", 1)
		return false
	end
	local resource = definitionResource or edfGetCreatorResource(element)
	return buildElement(getElementType(element), resource, edfGetCreatorClient(element), {}, editorMode, element)
end
