local edf = EDFServer.definitions
local constructors = EDFServer.constructors
local convert = EDFProperties.convert

--Creates an [elementType] element as defined in [fromResource] and represents it
function edfCreateElement(elementType, creatorClient, fromResource, parametersTable, editorMode)
	local theElement

	if not isElement(creatorClient) or getElementType(creatorClient)~="player" then
		outputDebugString("edfCreateElement: Non-existing creator specified",1)
		return false
	end

	if not edf[fromResource] then
		outputDebugString("edfCreateElement: Resource '"..getResourceName(fromResource).."'s definition isn't loaded.",1)
		return false
	end

	if not edf[fromResource]["elements"][elementType] then
		outputDebugString("edfCreateElement: Resource '"..getResourceName(fromResource).."' doesn't define type '"..elementType.."'.",1)
		return false
	end

	parametersTable = parametersTable or {}
	parametersTable.position = parametersTable.position or {0,0,0}
	parametersTable.rotation = parametersTable.rotation or {0,0,0}
	if edf[fromResource]["elements"][elementType].data.scale then
		parametersTable.scale = parametersTable.scale or 1
	else
		parametersTable.scale = nil
	end
	parametersTable.interior = parametersTable.interior or 0
	parametersTable.dimension = parametersTable.dimension or 0
	parametersTable.alpha = parametersTable.alpha or 255

	if constructors[elementType] then
		local childData = {}
		for property, propertyData in pairs(edf[fromResource]["elements"][elementType].data) do
			--try to get the given value in target datatype
			if parametersTable[property] ~= nil and convert[propertyData.datatype] then
				parametersTable[property] = convert[propertyData.datatype](parametersTable[property])
			end
			--store the value, or its default
			childData[property] = parametersTable[property] or propertyData.default
		end

		theElement = constructors[elementType](childData)
		if not theElement then
			return false
		end

		setElementInterior(theElement, parametersTable.interior)
		setElementDimension(theElement, parametersTable.dimension)
		setElementAlpha(theElement, parametersTable.alpha)

		-- setElementData if it is not an edf property
		for dataField, dataValue in pairs(parametersTable) do
			if not edf[fromResource]["elements"][elementType].data[dataField] then
				setElementData(theElement, dataField, dataValue)
			end
		end
	else
		local newElement = createElement(elementType)
		if not newElement then
			return false
		end

		for dataField, dataValue in pairs(parametersTable) do
			if dataField == "position" then
				edfSetElementPosition(newElement, dataValue[1], dataValue[2], dataValue[3])
			elseif dataField == "rotation" then
				edfSetElementRotation(newElement, dataValue[1], dataValue[2], dataValue[3], dataValue[4])
			elseif dataField == "scale" then
				edfSetElementScale(newElement, dataValue)
			elseif dataField == "interior" then
				if dataValue == -1 then
					setElementInterior(newElement, 0) -- Interior -1 only works on removeWorldModel (But element data must be set to -1)
				else
					setElementInterior(newElement, dataValue)
				end
				setElementData(newElement, dataField, dataValue)
			elseif dataField == "dimension" then
				setElementDimension(newElement, dataValue)
			elseif dataField == "alpha" then
				setElementAlpha(newElement, dataValue)
			else
				setElementData(newElement, dataField, dataValue)
			end
		end

		theElement = edfRepresentElement(newElement, fromResource, parametersTable, editorMode)
		if not theElement then
			destroyElement(newElement)
			return false
		end
	end

	edfSetCreatorResource(theElement,fromResource)
	edfSetCreatorClient(theElement,creatorClient)

	return theElement
end

function edfCloneElement(theElement, editorMode, definitionResource)
	if not isElement(theElement) then
		outputDebugString("edfCloneElement: Invalid element specified.",1)
		return false
	end
	local creatorResource = definitionResource or edfGetCreatorResource(theElement)
	local creatorClient = edfGetCreatorClient(theElement)
	local elementType = getElementType(theElement)

	if not edf[creatorResource] then
		outputDebugString("edfCreateElement: Resource '"..getResourceName(creatorResource).."'s definition isn't loaded.",1)
		return false
	end

	if not edf[creatorResource]["elements"][elementType] then
		outputDebugString("edfCreateElement: Resource '"..getResourceName(creatorResource).."' doesn't define type '"..elementType.."'.",1)
		return false
	end

	local parametersTable = {}
	parametersTable.position = {edfGetElementPosition(theElement)} or {0,0,0}
	parametersTable.rotation = {edfGetElementRotation(theElement)} or {0,0,0}
	if edf[creatorResource]["elements"][elementType].data.scale then
		parametersTable.scale = edfGetElementScale(theElement) or 1
	end
	parametersTable.interior = edfGetElementInterior(theElement) or 0
	parametersTable.dimension = edfGetElementDimension(theElement) or 0
	parametersTable.alpha = edfGetElementAlpha(theElement) or 255

	if constructors[elementType] then
		for property, propertyData in pairs(edf[creatorResource]["elements"][elementType].data) do
			--try to get the given value in target datatype
			if convert[propertyData.datatype] then
				parametersTable[property] = convert[propertyData.datatype](parametersTable[property])
			end
		end

		local oldElement = theElement
		theElement = cloneElement(theElement)

		-- For things that cloneElement doesn't actually clone
		if elementType == "marker" then
			for _, property in ipairs({"targetcolor", "targetsize"}) do
				local value = getElementData(oldElement, property)
				if value ~= nil then
					setElementData(theElement, property, value)
				end
			end
			edfSetMarkerTarget(theElement, getElementData(oldElement, "target"))
			edfApplyMarkerTargetArrowProperties(theElement,
				getElementData(theElement, "targetcolor"), getElementData(theElement, "targetsize"))
		end
		if (getElementType(theElement) == "vehicle" and getVehicleType(theElement) == "Train") then
			setTrainDerailed(theElement, true)
		end
		if getElementType(oldElement) == "object" and isElementDoubleSided(oldElement) then
			setElementDoubleSided(theElement, true)
		end
		if getElementType(oldElement) == "object" then
			setObjectScale(theElement, getObjectScale(oldElement))
		end
		if getElementType(oldElement) == "vehicle" then
			setVehiclePaintjob(theElement, getVehiclePaintjob(oldElement))
		end

		setElementInterior(theElement, parametersTable.interior)
		setElementDimension(theElement, parametersTable.dimension)
		setElementAlpha(theElement, parametersTable.alpha)
	else
		local newElement = cloneElement(theElement)
		if not newElement then
			return false
		end

		for dataField, dataValue in pairs(parametersTable) do
			if dataField == "position" then
				edfSetElementPosition(newElement, dataValue[1], dataValue[2], dataValue[3])
			elseif dataField == "rotation" then
				edfSetElementRotation(newElement, dataValue[1], dataValue[2], dataValue[3])
			elseif dataField == "scale" then
				edfSetElementScale(newElement, dataValue)
			else
				setElementData(newElement, dataField, dataValue)
			end
		end

		theElement = edfRepresentElement(newElement, creatorResource, parametersTable, editorMode)
		if not theElement then
			destroyElement(newElement)
			return false
		end
	end

	edfSetCreatorResource(theElement,creatorResource)
	edfSetCreatorClient(theElement,creatorClient)

	return theElement
end
