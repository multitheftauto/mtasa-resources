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
	-- cloneElement copies data, including the source's physical handle.
	if cloning and edfGetHandle(element) then removeElementData(element, "edf:handle") end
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
		elseif key == "alpha" then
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
		setVehicleOverrideLights(element, getVehicleOverrideLights(source))
		setVehiclePlateText(element, getVehiclePlateText(source))
		if getVehicleSirensOn(source) then setVehicleSirensOn(element, true) end
		local gearDown = getVehicleLandingGearDown(source)
		if gearDown ~= getVehicleLandingGearDown(element) then setVehicleLandingGearDown(element, gearDown) end
	elseif kind == "pickup" then
		local pickupType = getPickupType(source)
		if pickupType == 0 or pickupType == 1 then
			setPickupType(element, pickupType, getPickupAmount(source))
		end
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
		if kind == "removeWorldObject" and data.interior == 0 and tonumber(getElementData(source, "interior")) == -1 then
			data.interior = -1
		end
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
		if source then
			if kind == "water" then
				local vertices = {}
				for i = 1, 4 do
					local x, y, z = getWaterVertexPosition(source, i)
					if not x then break end
					vertices[#vertices+1], vertices[#vertices+2], vertices[#vertices+3] = x, y, z
				end
				data.shallow = edfGetElementProperty(source, "shallow")
				vertices[#vertices+1] = data.shallow
				element = createWater(unpack(vertices))
			else
				element = cloneElement(source)
			end
			if not element then return false end
			copyNativeProperties(source, element, kind)
		elseif kind == "water" and data.waterPoints then
			data.waterPoints[#data.waterPoints+1] = convert.boolean(data.shallow) == true
			element = createWater(unpack(data.waterPoints))
			if not element then return false end
			data.waterPoints = nil
		else
			local values = {}
			for key, field in pairs(fields) do
				local converter = convert[field.datatype]
				if converter and data[key] ~= nil then data[key] = converter(data[key]) end
				values[key] = data[key]
				if values[key] == nil then values[key] = field.default end
			end
			element = constructors[kind](values)
			if not element then return false end
		end
		if kind == "water" then
			setElementData(element, "shallow", convert.boolean(data.shallow) == true)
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
