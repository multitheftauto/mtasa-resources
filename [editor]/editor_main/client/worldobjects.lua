local editor = EditorState

-- Catch create event and switch on 'Select World Building Mode'
addEvent ( "onClientElementPreCreate" )
addEventHandler( "onClientElementPreCreate", root,
	function ( elementType, resourceName, creationParameters, attachLater, shortcut )
		if ( shortcut == "selworld" or elementType == "removeWorldObject" ) then
			editor.selectWorldBuilding = true
			editor.removeWorldBuilding = ( elementType == "removeWorldObject" )
			cancelEvent ( )
		end
	end
)

-- Use the click's current target even if the pointer moved since the last render.
function handleWorldBuildingMode(keyState)
	if keyState ~= "down" or not editor.selectWorldBuilding then return false end
	local element, _, _, _, building = getTargetedElement()
	local remove = editor.removeWorldBuilding
	maybeCancelWorldBuildingMode(keyState)
	if element or not building then return true end

	local parameters = {model = building.id, position = {building.x, building.y, building.z}}
	if remove then
		local object = createObject(building.id, building.x, building.y, building.z)
		parameters.radius = (object and edf.edfGetElementRadius(object) or 15) + 2
		if object then destroyElement(object) end
		parameters.lodModel = building.LODid
		parameters.interior = editor.workingInterior == 0 and -1 or editor.workingInterior
		triggerServerEvent("doCreateElement", localPlayer, "removeWorldObject", "editor_main", parameters, false)
	else
		parameters.rotation = {building.rx, building.ry, building.rz}
		doCreateElement("object", "editor_main", parameters)
	end
	return true
end

-- Catch click and cancel 'Select World Building Mode'
function maybeCancelWorldBuildingMode(keyState)
	if keyState == "down" then
		editor.selectWorldBuilding = false
		editor.removeWorldBuilding = false
	end
end
