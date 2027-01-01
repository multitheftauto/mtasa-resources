local definitionState = EditorState.definitions
local mapState = EditorState.map

local DESTROYED_ELEMENT_DIMENSION = getWorkingDimension() + 1
local function toAttribute(value)
	if type(value) == "table" then
		if type(value[1]) == "table" then --Assume its a camera type
			return table.concat(value[1], ',')..","..table.concat(value[2], ',')
		else
			return table.concat(value, ',')
		end
	elseif isElement(value) then
		return getElementID(value)
	else
		return tostring(value)
	end
end

local specialSyncers = {
	position = function() end,
	rotation = function() end,
	scale = function(element) return edf.edfGetElementScale(element) end,
	dimension = function(element) return getElementData(element, "me:dimension") or 0 end,
	interior = function(element)
		local interior = edf.edfGetElementInterior(element)
		if interior == 0 and getElementType(element) == "removeWorldObject" and tonumber(getElementData(element, "interior")) == -1 then return -1 end
		return interior
	end,
	alpha = function(element) return edf.edfGetElementAlpha(element) end,
	parent = function(element) return getElementData(element, "me:parent") end,
}

local illegalPrefixes = { ["me"]=true,["edf"]=true }
local function getMapElementData ( element )
	local elementData = getAllElementData ( element )
	elementData.id = nil -- The native ID was already written and may differ from copied data.
	local kind = getElementType(element)
	-- Native transforms use the map's rotation order. Clones and live edits
	-- can leave the original XML coordinates in element data.
	if kind == "object" or kind == "building" or kind == "vehicle" or kind == "ped" then
		elementData.position = {getElementPosition(element)}
		elementData.posX, elementData.posY, elementData.posZ = nil, nil, nil
		elementData.rotX, elementData.rotY, elementData.rotZ = nil, nil, nil
		if kind == "ped" then
			elementData.rotation = nil
			elementData.rotZ = select(3, getElementRotation(element))
		else
			elementData.rotation = {getElementRotation(element)}
		end
		if kind == "building" then
			elementData.model, elementData.collisions = nil, nil
		elseif kind == "object" then
			elementData.scale, elementData.scaleX, elementData.scaleY, elementData.scaleZ = nil, nil, nil, nil
		end
	elseif kind == "editorEffect" or kind == "editorLight" or kind == "editorSearchLight" then
		elementData.position = {getElementPosition(element)}
		elementData.rotation = {edf.edfGetElementRotation(element)}
		elementData.posX, elementData.posY, elementData.posZ = nil, nil, nil
		elementData.rotX, elementData.rotY, elementData.rotZ = nil, nil, nil
	elseif kind == "editorSound" or Polygon.isShape(kind) then
		if kind ~= "editorSound" then elementData.interior = nil end
		elementData.position = {getElementPosition(element)}
		elementData.posX, elementData.posY, elementData.posZ = nil, nil, nil
		elementData.rotation, elementData.rotX, elementData.rotY, elementData.rotZ = nil, nil, nil, nil
	elseif kind == "water" then
		elementData.position = {getElementPosition(element)}
		elementData.posX, elementData.posY, elementData.posZ = nil, nil, nil
		elementData.sizeX, elementData.sizeY, elementData.rotation = nil, nil, nil
		-- Native maps read numbered vertices, including the Z of each corner.
		for i = 1, 4 do
			local x, y, z = getWaterVertexPosition(element, i)
			elementData["posX"..i], elementData["posY"..i], elementData["posZ"..i] = x or nil, y, z
		end
	elseif kind == "radararea" then
		-- The native area has a 2D origin. Its preview height is editor-only.
		elementData.position, elementData.posZ = nil, nil
		elementData.posX, elementData.posY = getElementPosition(element)
		elementData.sizeX, elementData.sizeY, elementData.color = nil, nil, nil
	elseif kind == "blip" then
		elementData.position = {getElementPosition(element)}
		elementData.posX, elementData.posY, elementData.posZ = nil, nil, nil
		-- Use the live EDF getters above even after cloning a loaded blip.
		elementData.icon, elementData.size, elementData.color = nil, nil, nil
		elementData.visibleDistance, elementData.ordering = nil, nil
	elseif kind == "pickup" then
		-- The native pickup can cap amounts or respawn times on load.
		if elementData.amount ~= "random" then elementData.amount = nil end
		elementData.respawn = nil
	end
	for dataName,dataValue in pairs(elementData) do
		local prefix = dataName:match('^(.-):')
		if prefix and illegalPrefixes[prefix] then
			elementData[dataName] = nil
		end
	end
	return elementData
end

local function round(num, idp)
	num = tonumber(num)
	if not num then
		return 0
	end
	local mult = 10^(idp or 0)
	return math.floor(num * mult + 0.5) / mult
end

local function createElementAttributesForSaving(xmlNode, element)
	-- Create element subnode
	local elementNode = xmlCreateChild(xmlNode, getElementType(element))
	-- Add an ID attribute first off
	xmlNodeSetAttribute(elementNode, "id", getElementID(element))
	-- Dump raw properties from the getters
	local schema = definitionState.loaded[edf.edfGetCreatorResource(element)].elements[getElementType(element)]
	local dataFields = schema.data
	local object = getElementType(element) == "object"
	if object then
		local x, y, z = getObjectScale(element)
		x, y, z = round(x, 4), round(y, 4), round(z, 4)
		if x == y and y == z then
			if x ~= 1 then xmlNodeSetAttribute(elementNode, "scale", x) end
		else
			xmlNodeSetAttribute(elementNode, "scaleX", x)
			xmlNodeSetAttribute(elementNode, "scaleY", y)
			xmlNodeSetAttribute(elementNode, "scaleZ", z)
		end
	end
	for dataField, dataDefinition in pairs(dataFields) do
		if not (object and dataField:match("^scale[XYZ]?$")) and (dataField ~= "id" and dataField ~= "color1" and dataField ~= "color2" and dataField ~= "color3" and dataField ~= "color4") then
			local value
			if ( specialSyncers[dataField] ) then
				value = specialSyncers[dataField](element)
				if dataField == "scale" and value then value = round(value, 4) end
			else
				value = edf.edfGetElementProperty(element, dataField)
			end
			if type(value) == "number" or type(value) == "string" then
				if dataDefinition.persistDefault == true or dataDefinition.default ~= value then
					xmlNodeSetAttribute(elementNode, dataField, value )
				end
			end
		end
	end
	-- Dump properties to attributes
	local posSetX, posSetY, posSetZ = false, false, false
	for dataName, dataValue in orderedPairs(getMapElementData(element)) do
		if ( dataName == "position" ) then
			xmlNodeSetAttribute(elementNode, "posX", toAttribute(round(dataValue[1], 5)))
			xmlNodeSetAttribute(elementNode, "posY", toAttribute(round(dataValue[2], 5)))
			xmlNodeSetAttribute(elementNode, "posZ", toAttribute(round(dataValue[3], 5)))
			posSetX, posSetY, posSetZ = true, true, true
		elseif ( dataName == "rotation" ) then
			-- old race maps rotation isn't a table, so we need to convert it to a table
			if type(dataValue) ~= "table" then
				dataValue = { 0, 0, tonumber(dataValue) or 0 }
			end
			if dataValue[4] == "ZYX" then
				-- Custom vehicle handles already use the map's ZYX order.
				local vehicle = false
				for _, child in ipairs(schema.children or {}) do
					if child.type == "vehicle" then vehicle = true break end
				end
				if not vehicle then euler_ZYX_to_ZXY(dataValue) end
			end
			xmlNodeSetAttribute(elementNode, "rotX", toAttribute(round(dataValue[1], 3)))
			xmlNodeSetAttribute(elementNode, "rotY", toAttribute(round(dataValue[2], 3)))
			xmlNodeSetAttribute(elementNode, "rotZ", toAttribute(round(dataValue[3], 3)))
		elseif ( dataName == "scale" ) then
			if dataFields.scale then
				xmlNodeSetAttribute(elementNode, "scale", toAttribute(round(dataValue, 4)))
			end
		elseif ( dataName == "posX" or dataName == "posY" or dataName == "posZ") then
			xmlNodeSetAttribute(elementNode, dataName, toAttribute(round(dataValue, 5)))
			if (dataName == "posX") then
				posSetX = true
			elseif (dataName == "posY") then
				posSetY = true
			else
				posSetZ = true
			end
		elseif ( dataName == "rotX" or dataName == "rotY" or dataName == "rotZ") then
			xmlNodeSetAttribute(elementNode, dataName, toAttribute(round(dataValue, 3)))
		elseif not dataName:match("^color[1-4]$") then
			local dataDefinition = dataFields[dataName]
			-- Defined appearance fields were saved from live values above.
			local skip = specialSyncers[dataName] and (dataDefinition or dataValue == getWorkingDimension())
			if not skip and (not dataDefinition or dataDefinition.persistDefault or dataDefinition.default ~= dataValue) then
				xmlNodeSetAttribute(elementNode, dataName, toAttribute(dataValue))
			end
		end
	end
	-- Ensure that the element has a position set, else the map file can't load
	-- This situation occurs when map is saved while someone is placing a new object.
	if not posSetX or not posSetY or (not posSetZ and getElementType(element) ~= "radararea") then
		local x, y, z = getElementPosition(element)
		xmlNodeSetAttribute(elementNode, "posX", toAttribute(round(x, 5)))
		xmlNodeSetAttribute(elementNode, "posY", toAttribute(round(y, 5)))
		xmlNodeSetAttribute(elementNode, "posZ", toAttribute(round(z, 5)))
	end
	-- Save vehicle colors
	if ( getElementType(element) == "vehicle" ) then
		local vc = {getVehicleColor(element, true)}
		local colorString = vc[1]..","..vc[2]..","..vc[3]..","..vc[4]..","..vc[5]..","..vc[6]..","..vc[7]..","..vc[8]..","..vc[9]..","..vc[10]..","..vc[11]..","..vc[12]
		xmlNodeSetAttribute(elementNode, "color", toAttribute(colorString))
	end
	return elementNode
end

local function writeChildren(parent, elements, children, checkTime)
	for i, element in ipairs(elements) do
		checkTime(i)
		local node = createElementAttributesForSaving(parent, element)
		writeChildren(node, children[element], children, checkTime)
		children[element] = nil
	end
end

-- Full, quick, dump and test saves all use the same hierarchy and EDF rules.
function MapIO.writeElements(xml, started)
	local tick = getTickCount()
	local warned = false
	local function checkTime(index)
		local now = getTickCount()
		if now - tick <= 200 and not (EditorState.debugLoadSave and index < 40) then return end
		if not warned and now - started > 3000 then
			editor_gui.outputMessage("The map is being saved... (this could take a while)", root, 255, 0, 0)
			warned = true
		end
		coroutine.yield()
		tick = getTickCount()
	end

	local roots, children, used = {}, {}, {}
	for i, element in ipairs(getElementChildren(mapState.container)) do
		checkTime(i)
		if not edf.edfIsRepresentation(element) and getElementDimension(element) ~= DESTROYED_ELEMENT_DIMENSION then
			local parent = getElementData(element, "me:parent")
			children[element] = children[element] or {}
			if not parent or getElementType(parent) == "map" then
				table.insert(roots, element)
			else
				children[parent] = children[parent] or {}
				table.insert(children[parent], element)
			end
			used[getResourceName(edf.edfGetCreatorResource(element))] = true
		end
	end

	-- Race checkpoint scaling also requires the editor definition.
	if used.race then used.editor_main = true end
	xmlNodeSetAttribute(xml, "xmlns:edf", "https://wiki.multitheftauto.com/wiki/Resource:Editor/EDF")
	local names = {}
	for name in pairs(used) do
		table.insert(names, name)
	end
	if #names > 0 then
		xmlNodeSetAttribute(xml, "edf:definitions", table.concat(names, ","))
	end
	writeChildren(xml, roots, children, checkTime)
	-- A loop or missing parent leaves unreachable elements in the index.
	return next(children) == nil
end
