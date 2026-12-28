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

-- Catch click and create copy of a world building
function handleWorldBuildingMode(keyState)
	if ( keyState == "down" ) then
		if editor.selectWorldBuilding then
			if editor.worldBuildingInfo then
				if ( editor.removeWorldBuilding ) then
					local tempElement = createObject ( editor.worldBuildingInfo.id, editor.worldBuildingInfo.x, editor.worldBuildingInfo.y, editor.worldBuildingInfo.z )
					local radius = (tempElement and edf.edfGetElementRadius(tempElement) or 15) + 2
					if tempElement then destroyElement(tempElement) end
					local creationParameters = {}
					creationParameters.model = editor.worldBuildingInfo.id
					creationParameters.lodModel = editor.worldBuildingInfo.LODid
					creationParameters.radius = radius
					creationParameters.position = { editor.worldBuildingInfo.x, editor.worldBuildingInfo.y, editor.worldBuildingInfo.z }
					creationParameters.interior = editor.workingInterior
					if creationParameters.interior == 0 then
						creationParameters.interior = -1
					end
					triggerServerEvent ( "doCreateElement", localPlayer, "removeWorldObject", "editor_main", creationParameters, false )
				else
					local creationParameters = {}
					creationParameters.model = editor.worldBuildingInfo.id
					creationParameters.position = { editor.worldBuildingInfo.x, editor.worldBuildingInfo.y, editor.worldBuildingInfo.z }
					creationParameters.rotation = { editor.worldBuildingInfo.rx, editor.worldBuildingInfo.ry, editor.worldBuildingInfo.rz }
					doCreateElement("object", "editor_main", creationParameters)
				end
			end
			editor.selectWorldBuilding = false
			editor.removeWorldBuilding = false
			return true
		end
	end
	return false
end

-- Catch click and cancel 'Select World Building Mode'
function maybeCancelWorldBuildingMode(keyState)
	if keyState == "down" then
		editor.selectWorldBuilding = false
		editor.removeWorldBuilding = false
	end
end
