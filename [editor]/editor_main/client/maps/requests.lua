function openResource ( resourceName )
	triggerServerEvent ( "openResource", localPlayer, resourceName )
end

function saveResource ( resourceName, directory )
	triggerServerEvent ( "saveResource", localPlayer, resourceName, nil, directory )
end

function newResource ()
	triggerServerEvent("newResource",localPlayer)
end

-- The GUI also listens for new/open notifications on this event.
local responses = {}

function responses.open(success)
	if not success then
		exports.dialogs:messageBox("Error", "Map resource could not be started!", false, "ERROR", "OK")
		return
	end
	for _, vehicle in ipairs(getElementsByType("vehicle")) do
		makeVehicleStatic(vehicle)
	end
	editor_gui.closeLoadDialog()
end

function responses.save(success, reason)
	if success then
		editor_gui.closeSaveDialog()
	else
		exports.dialogs:messageBox("Error", "Map resource could not be saved! " .. (reason or ""), false, "ERROR", "OK")
		editor_gui.restoreSaveDialog()
	end
end

function responses.quickSave(_, reason)
	responses.save(false, reason or "The target resource may be in .zip format or corrupted.")
end

function responses.test(_, reason)
	exports.dialogs:messageBox("Error", "Test resource could not be started! " .. (reason or ""), false, "ERROR", "OK")
	editor_gui.stopTest()
end

function responses.close()
	editor_gui.closeSaveDialog()
	editor_gui.closeLoadDialog()
end

addEvent("saveloadtest_return", true)
addEventHandler("saveloadtest_return", root, function(command, success, _, reason)
	local respond = responses[command]
	if respond then respond(success, reason) end
end)
