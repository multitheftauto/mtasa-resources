local types = EDFProperties.types
local changedEvent = isClient() and "onClientElementPropertyChanged" or "onElementPropertyChanged"

local function getField(element, property)
	local fields = types[getElementType(element)]
	return fields and fields[property]
end

-- Representation parts mirror the native value. Only the owner stores the
-- edited property and emits the change event.
local function updateRepresentations(element, property, value)
	for _, child in ipairs(getElementChildren(element)) do
		if edfGetParent(child) == element then
			local inherited = getElementData(child, "edf:inherited", false)
			local name = inherited and inherited[property]
			if name then
				if name == true then name = property end
				local field = getField(child, name)
				if field and field.set then
					field.set(child, value)
				else
					updateRepresentations(child, name, value)
				end
			end
		end
	end
end

function edfSetElementProperty(element, property, value, synchronize)
	local field = getField(element, property)
	if field and field.set and not field.set(element, value) then return false end
	updateRepresentations(element, property, value)
	setElementData(element, property, value, synchronize ~= false)
	triggerEvent(changedEvent, element, property)
	return true
end

function edfGetElementProperty(element, property)
	local field = getField(element, property)
	if field and field.get then return field.get(element) end
	return getElementData(element, property)
end
