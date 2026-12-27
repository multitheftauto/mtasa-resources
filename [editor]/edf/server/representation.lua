local edf = EDFServer.definitions
local createdRepresentations = EDFServer.representations
local constructors = EDFServer.constructors
local convert = EDFProperties.convert
local DUMMY_ID = 3045

--Checks element data for conformity with its type spec
local function checkElementData(theElement, dataField, dataDefinition)
	local theData = getElementData(theElement, dataField)

	if dataField == 'position' or dataField == 'rotation' then
		-- Position and rotation are not single strings with a special format that needs checking
		return false
	elseif not theData then
		-- if there is no data, set it to default
		theData = dataDefinition.default
	else
		-- if there is data, we're checking the type matches
		local correctType = dataDefinition.datatype
		-- if we don't have a conversion function for this datatype, default to string
		if not convert[correctType] then
			correctType = "string"
		end

		local convertedValue = convert[correctType](theData, dataDefinition.validvalues)

		-- if the attribute has an invalid type,
		if convertedValue == nil then
			-- output a warning
			local warning = "Attribute '"..dataField.."' has an invalid type in element '"..getElementType(theElement).."': should be '"..correctType.."'."
			outputDebugString(warning,2)
			-- and set it to default
			theData = dataDefinition.default
		else
			theData = convertedValue
		end
	end

	-- if there is still no data (because it wasn't set and there was no default)...
	if theData == nil then
		if dataDefinition.required then
			--...and the data is required, then it is an error and we have to stop here
			outputDebugString("Attribute '"..dataField.."' missing in element '"..getElementType(theElement).."'.", 1)
			return nil
		else
			return false
		end
	end

	-- we set the new element data in case we have changed it
	setElementData(theElement, dataField, theData)

	return theData
end

--Represents an [element] according to its definition in edf[resource].elements
function edfRepresentElement(theElement, resource, parentData, editorMode, restricted)
	local elementType = getElementType(theElement)

	-- make elementDefinition point to the element's definition
	local elementDefinition = edf[resource]["elements"][elementType]

	-- quit if that resource doesn't have a representation for it
	if not elementDefinition then
		outputDebugString('No definition for ' .. elementType)
		return false
	end

	-- if a creator resource doesn't exist, set it as the new resource
	setElementData ( theElement, "edf:creatorResource", getResourceName(resource) )

	-- don't represent it if that'd make it go over the instance limit
	local limit = elementDefinition.limit
	if limit and #getElementsByType(elementType) > limit then
		outputDebugString("'"..elementType.."' limit exceeded, not representing.",2)
		return false
	end

	-- check all defined fields for validity and stores them in a parent data table
	parentData = parentData or {}
	for dataField, dataDefinition in pairs(elementDefinition.data) do
		local checkedData = checkElementData(theElement, dataField, dataDefinition)
		if checkedData == nil then
			outputDebugString('Failed validation for ' .. elementType .. '!' .. dataField)
			return false
		end

		parentData[dataField] = checkedData
	end

	if elementType == "marker" then
		edfSetMarkerTarget(theElement, parentData.target)
		edfApplyMarkerTargetArrowProperties(theElement, parentData.targetcolor, parentData.targetsize)
	end

	-- get basic element properties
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

	setElementInterior( theElement, parentData.interior)
	setElementDimension ( theElement, parentData.dimension )
	setElementAlpha ( theElement, parentData.alpha )

	-- if there are children,
	if #elementDefinition.children > 0 then
		-- determine if the element children will be glued together
		-- (always glue them if we're on editor mode)

		local glued = elementDefinition.glued or editorMode

		local dummyElement

		if glued then
			dummyElement = createObject(
				DUMMY_ID,
				parentData.position[1],
				parentData.position[2],
				parentData.position[3],
				parentData.rotation[1],
				parentData.rotation[2],
				parentData.rotation[3]
			)
			-- Match the rotation order used when saving elements with a vehicle representation.
			for _, child in ipairs(elementDefinition.children) do
				if child.type == "vehicle" then
					setElementData(dummyElement, "edf:rotationOrder", "ZYX")
					setElementRotation(dummyElement, parentData.rotation[1], parentData.rotation[2], parentData.rotation[3], "ZYX")
					break
				end
			end
			setElementDimension(dummyElement, parentData.dimension)
			setElementAlpha(dummyElement, parentData.alpha)
			setElementInterior(dummyElement, parentData.interior)

			setElementParent(dummyElement, theElement)
			setElementData(dummyElement, "edf:rep", true)
			setElementData(dummyElement, "edf:dummy", true)
			setElementData(theElement, "edf:handle", dummyElement)
			table.insert(createdRepresentations[resource], dummyElement)
			--
			triggerClientEvent ( "hideDummy", dummyElement )
		end

		-- for each child,
		for index, definedChild in ipairs(elementDefinition.children) do
			local component, componentHandle
			local inherited = {}
			-- skip editor-only reps if not in editor mode
			if editorMode then
				-- if it is a basic type,
				if constructors[definedChild.type] then
					-- we'll build a new table with this child's data
					local childData = {}
					-- for each defined datafield and its value,
					for dataField, dataValue in pairs(definedChild.data) do
						-- if it has to be inherited,
						if
							type(dataValue) == "string" and
							string.sub(dataValue,1,1) == '!' and
							string.sub(dataValue, -1) == '!'
						then
							inherited[string.sub(dataValue,2,-2)] = dataField
							-- get it from the parent data table
							local parentDataField = string.sub(dataValue,2,-2)
							dataValue = parentData[parentDataField]

						-- if it is a position or rotation, add the parent's
						elseif
							dataField == "position" or dataField == "rotation"
						then
							local newCoord = {}
							for i, value in ipairs(dataValue) do
								newCoord[i] = value + parentData[dataField][i]
							end
							dataValue = newCoord
						end

						childData[dataField] = dataValue
					end

					-- create our basic element
					component = constructors[definedChild.type](childData)

					componentHandle = component

					setElementInterior(component, parentData.interior)
					setElementDimension(component, parentData.dimension)
					setElementAlpha(component, parentData.alpha)

				-- if it is a custom type,
				else
					-- build a restriction table if we don't have one,
					restricted = restricted or {}
					-- and mark our current type as restricted
					restricted[elementType] = true

					-- if the type was restricted, warn and don't do anything
					if restricted[definedChild.type] then
						outputDebugString("Circular inclusion in element '"..elementType.."': you can't include the type '"..definedChild.type.."' again.",2)
					else
						component = createElement(definedChild.type)

						-- we'll build a new table with this element's data,
						-- based on that of its parent
						local subParentData = parentData
						-- for each defined datafield and its value,
						for dataField, dataValue in pairs(definedChild.data) do
							-- if it has to be inherited,
							if
								type(dataValue) == "string" and
								string.sub(dataValue,1,1) == '!' and
								string.sub(dataValue, -1) == '!'
							then
								inherited[string.sub(dataValue,2,-2)] = true
							end
							subParentData[dataField] = dataField
						end

						component = edfRepresentElement(component, resource, subParentData, editorMode, restricted)
						componentHandle = edfGetHandle(component)
					end
				end

				if component then
					setElementData (component,"edf:inherited",inherited)
					setElementParent(component, theElement)
					setElementData(component, "edf:rep", true)

					if glued then
						local offX, offY, offZ = unpack(definedChild.data.position or {0,0,0})
						local offRX, offRY, offRZ = unpack(definedChild.data.rotation or {0,0,0})
						attachElements(componentHandle, dummyElement, offX, offY, offZ, offRX, offRY, offRZ)
					end
					table.insert(createdRepresentations[resource],component)
				end
			end
		end --for loop
	end --if check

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
