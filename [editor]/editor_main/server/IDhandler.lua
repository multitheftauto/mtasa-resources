local trailers = {
	[606]="Baggage Trailer (Covered)", [607]="Baggage Trailer (Uncovered)", [610]="Farm Trailer", [611]="Street Clean - Trailer",
	[584]="Petrol Trailer", [608]="Stairs", [435]="Cargo Trailer 1", [450]="Cargo Trailer 2", [591]="Cargo Trailer 3"
}

local function getEditorVehicleName(ID)
	if not ID then return "" end
	local name = getVehicleNameFromModel(ID) or ""
	if #name > 0 then return name end
	return trailers[ID] or ""
end

-- gets a friendly name from a category ID
local nameFromCategoryID = {
	objectID = function(ID)
		return getObjectNameFromModel ( tonumber(ID) )
	end,
	vehicleID = function(ID)
		return getEditorVehicleName(tonumber(ID))
	end,
	weaponID = function(ID)
		return getWeaponNameFromID ( tonumber(ID) )
	end,
	markerType = function(ID)
		return ID
	end,
	pickupType = function(ID)
		local IDAsNumber = tonumber(ID)
		if IDAsNumber then
			return getWeaponNameFromID(IDAsNumber)
		else
			return ID
		end
	end,
}

local function getSchema(element)
	local resource = edf.edfGetCreatorResource(element)
	local definition = EditorState.definitions.loaded[resource == edf.res and getThisResource() or resource]
	return definition and definition.elements[getElementType(element)]
end

function ElementEdit.affectsID(element, fields)
	local schema = getSchema(element)
	if not schema then return false end
	for _, field in ipairs(fields) do
		local data = schema.data[field]
		if data and nameFromCategoryID[data.datatype] then return true end
	end
	return false
end

-- assigns a new unique ID to an element
function assignID ( theElement )
	local elementType = getElementType(theElement)
	local elementDefinition = getSchema(theElement)
	local elementID = getElementID( theElement )

	-- if it doesn't have an ID or it isn't unique,
	if not elementID or elementID == "" or getElementByID(elementID) ~= theElement then
		-- prepare the ID string. Append the element type first,
		local idString = elementType

		-- then all category-based properties' values' names,
		if elementDefinition then
			for dataField, dataDefinition in pairs( elementDefinition.data ) do
				local nameGetter = nameFromCategoryID[dataDefinition.datatype]
				if nameGetter then
					local dataValue = edf.edfGetElementProperty(theElement, dataField)
					local valueName = nameGetter(dataValue)
					if valueName then
						idString = idString .. " ("..tostring(valueName)..")"
					end
				end
			end
		end

		-- and lastly, find an unused index, and set the ID
		local i = 1
		while true do
			local newID = idString .. " ("..i..")"
			if getElementByID ( newID ) == false then
				setElementID( theElement, newID )
				setElementData( theElement, "id", newID )
				setElementData( theElement, "me:ID", newID )
				setElementData( theElement, "me:autoID", true )
				break
			else
				i = i + 1
			end
		end
	end
end
