function MapIO.updateWorldObject(element, update)
	local model = tonumber(getElementData(element, "model"))
	if not model then return end
	local lodModel = tonumber(getElementData(element, "lodModel"))
	local posX = getElementData ( element, "posX" )
	local posY = getElementData ( element, "posY" )
	local posZ = getElementData ( element, "posZ" )
	local interior = getElementData ( element, "interior" )
	local radius = getElementData ( element, "radius" )
	update(model, radius, posX, posY, posZ, interior)
	if lodModel and lodModel > 0 and lodModel ~= model then
		update(lodModel, radius, posX, posY, posZ, interior)
	end
end

local function onWorldObjectCreateOrDestroy()
	-- Test maps restore their own models, even when their element data was cleared.
	if isEditorOpeningResource() or getElementType(source) ~= "removeWorldObject" then return end
	-- Discarding an already hidden element fires the native destroy event again.
	if source ~= EditorState.history.discarding and getElementParent(source) == EditorState.map.container then
		MapIO.updateWorldObject(source, eventName == "onElementCreate" and removeWorldModel or restoreWorldModel)
	end
end
addEventHandler("onElementCreate", root, onWorldObjectCreateOrDestroy)
addEventHandler("onElementDestroy", root, onWorldObjectCreateOrDestroy)

local function applyWorldObjectRemoval()
	for _, element in ipairs(getElementsByType("removeWorldObject", EditorState.map.container)) do
		if getElementDimension(element) == getWorkingDimension() then
			MapIO.updateWorldObject(element, removeWorldModel)
		end
	end
end

addEvent("editor.fullTestEnded", false)
addEventHandler("editor.fullTestEnded", root, function() setTimer(applyWorldObjectRemoval, 1000, 1) end) -- Timer is required
