local elementDefinitions = {}
EditorState.elementDefinitions = elementDefinitions

addEventHandler("doLoadEDF", root,
	function(definition, resourceName)
		elementDefinitions[resourceName] = definition.elements
	end
)

addEventHandler("doUnloadEDF", root,
	function(resourceName)
		elementDefinitions[resourceName] = nil
	end
)

function getRandomRotation()
	if exports["editor_gui"]:sx_getOptionData("randomizeRotation") ~= true then
		return {0, 0, 0}
	end

	local getAxis = exports["editor_gui"]:sx_getOptionData("randomizeRotationAxis")
	local rotationMap = {
		["X"] = function() return {math.random(0, 360), 0, 0} end,
		["Y"] = function() return {0, math.random(0, 360), 0} end,
		["Z"] = function() return {0, 0, math.random(0, 360)} end,
		["XY"] = function() return {math.random(0, 360), math.random(0, 360), 0} end,
		["XZ"] = function() return {math.random(0, 360), 0, math.random(0, 360)} end,
		["YZ"] = function() return {0, math.random(0, 360), math.random(0, 360)} end,
		["XYZ"] = function() return {math.random(0, 360), math.random(0, 360), math.random(0, 360)} end,
	}

	local rotationFunc = rotationMap[getAxis] or function() return {0, 0, 0} end
	return rotationFunc()
end

-- sends the element creation request
function doCreateElement ( elementType, resourceName, creationParameters, attachLater, shortcut )
	local definitions = elementDefinitions[resourceName]
	local definition = definitions and definitions[elementType]
	if not definition then
		editor_gui.outputMessage("This element definition is no longer available.", 255, 0, 0)
		return false
	end
	if elementType == "editorEffect" and not (creationParameters and creationParameters.effect) then
		return EditorState.openEffectBrowser(resourceName, definition.data.effect.validvalues)
	end
	creationParameters = creationParameters or {}
	if (elementType == "editorColPolygon" and not creationParameters.points)
		or ((elementType == "water" or elementType == "editorSearchLight") and not creationParameters.position) then
		return editorBeginPointPlacement(resourceName, elementType)
	end
	editorCancelPolygon()
	if not creationParameters.position then
		local targetX, targetY, targetZ = processCameraLineOfSight()
		if elementType == "editorLight" then
			creationParameters.position = {targetX, targetY, targetZ + 1}
		elseif elementType == "editorEffect" or elementType == "editorSound" then
			creationParameters.position = {targetX, targetY, targetZ + 0.1}
		elseif elementType == "editorColShape" then
			creationParameters.position = {targetX, targetY, targetZ}
			creationParameters.interior = 0
		elseif elementType == "radararea" then
			creationParameters.posX = creationParameters.posX or targetX - (creationParameters.sizeX or definition.data.sizeX.default) / 2
			creationParameters.posY = creationParameters.posY or targetY - (creationParameters.sizeY or definition.data.sizeY.default) / 2
		elseif elementType ~= "object" and elementType ~= "vehicle" and elementType ~= "building" then
			creationParameters.position = nil
		else
			creationParameters.position = {targetX, targetY, targetZ + .5}
		end
		creationParameters.rotation = getRandomRotation()
	end

	if elementType == "building" then
		local pos = creationParameters.position
		if math.abs(pos[1]) > 3000 or math.abs(pos[2]) > 3000 then
			editor_gui.outputMessage("Buildings must be placed inside the GTA map boundaries.", 255, 190, 70)
			return false
		end
	end

	local requiresCreationBox = elementType == "editorSound" and not creationParameters.container
	if requiresCreationBox then
		creationParameters.interior = getWorkingInterior()
	end
	for dataField, dataDefinition in pairs(definition.data) do
		-- if it is required, doesn't have a default, and we don't have an initial value, show the creation box
		if dataDefinition.required and dataDefinition.default == nil and creationParameters[dataField] == nil then
			requiresCreationBox = true
			break
		end
	end

	if requiresCreationBox then
		editor_gui.openPropertiesBox(elementType, resourceName, nil, creationParameters, attachLater, shortcut)
	else
		creationParameters.interior = creationParameters.interior or getWorkingInterior()
		creationParameters.dimension = creationParameters.dimension or getWorkingDimension()

		if attachLater == nil then
			attachLater = true
		end
		if triggerEvent ( "onClientElementPreCreate", root, elementType, resourceName, creationParameters, attachLater, shortcut ) then
			triggerServerEvent( "doCreateElement", localPlayer, elementType, resourceName, creationParameters, attachLater, shortcut )
		end
	end
end

function doCloneElement ( element, attachMode )
	if getSelectedElement() and not dropElement(true) then return false end
	local rotationData
	if exports["editor_gui"]:sx_getOptionData("randomizeRotation") == true then
		rotationData = getRandomRotation()
	end
	triggerServerEvent( "doCloneElement", element, attachMode, false, rotationData )
end
