local mapState = EditorState.map

local fileTypes = { "script","map","file","config","html" }

local saving = false

function isEditorSaving()
	return saving
end

local function saveOrganizationalDirectory(directory)
	if (type(directory) ~= 'string') or (utf8.len(directory) == 0) then
		directory = 'none'
	else
		directory = '[' .. directory .. ']'
	end
	return set('*editor_main.mapResourceOrganizationalDirectory', directory)
end

local function prepareResource(job)
	local resource = getResourceFromName(job.resourceName)
	if job.quick then
		if not job.dump then backupMapFiles(job.resourceName) end
	elseif resource then
		if not mapmanager.isMap(resource) then
			return false, "You cannot overwrite non-map resources."
		end
		backupMapFiles(job.resourceName)
	else
		local directory = get("mapResourceOrganizationalDirectory")
		if directory and directory ~= "none" and directory:match("%[(%a+)%]") then
			resource = createResource(job.resourceName, directory)
		else
			resource = createResource(job.resourceName)
		end
		if not resource then
			return false, "Could not create resource. The resource directory may already exist or be invalid."
		end
		return resource
	end

	-- Quick saves replace only map files. Save As replaces the destination's contents.
	for _, fileType in ipairs(job.quick and {"map"} or fileTypes) do
		local files, reason = getResourceFiles(resource, fileType)
		if not files then
			if reason == "no resource" then refreshResources(false) end
			return false, "Could not overwrite " .. job.resourceName .. ": " .. tostring(reason)
		end
		for _, path in ipairs(files) do
			if not removeEditorResourceFile(resource, path, fileType) then
				return false, "Could not overwrite " .. job.resourceName .. ". The resource may be in .zip format."
			end
		end
	end
	return resource
end

local function writeMap(job)
	local resource, reason = prepareResource(job)
	if not resource then
		job.reason = reason
		return false
	end

	local extraNodes = {}
	if job.quick then
		clearResourceMeta(resource, true)
	elseif mapState.name and mapState.name ~= job.resourceName then
		extraNodes = copyResourceFiles(getResourceFromName(mapState.name), resource)
	end

	job.xml = createEditorMapFile(resource, job.filename)
	if not job.xml then
		job.reason = "Could not create " .. job.filename
		return false
	end
	MapIO.writeElements(job.xml, job.started)
	local saved = xmlSaveFile(job.xml)
	xmlUnloadFile(job.xml)
	job.xml = nil
	if not saved then
		job.reason = "Could not write " .. job.filename
		return false
	end

	local scriptSaved = MapIO.writeScriptingExtension(resource)
	if not job.quick then clearResourceMeta(resource, not job.test) end
	job.xml = xmlLoadFile(":" .. getResourceName(resource) .. "/meta.xml")
	if not job.xml or not MapIO.writeMetadata(job.xml, extraNodes, resource, job.filename, job.test) then
		job.reason = "Could not save the map metadata."
		return false
	end
	if not scriptSaved then
		job.reason = "Could not write the map scripting extension."
		return false
	end
	return true
end

local function finishSave(job, saved)
	saving = false
	if job.xml then xmlUnloadFile(job.xml) end
	if job.test then
		job.finished(saved)
		return
	end

	local player = job.player
	if not saved then
		local reason = job.reason or "An error occurred while saving the map."
		if player then
			triggerClientEvent(player, "saveloadtest_return", player, "save", false, job.resourceName, reason)
		else
			outputDebugString(reason, 1)
		end
		return
	end

	if job.quick then
		mapState.lastQuickSave = getTickCount()
		if job.dump then return end
		if mapState.name == MapIO.dumpResource then
			editor_gui.loadsave_getResources("saveAs", player)
			return
		end
		if job.saveAs then
			triggerClientEvent(player, "saveloadtest_return", player, "save", true)
		end
		editor_gui.outputMessage(stripHexCode(getPlayerName(player)) .. " saved the map.", root, 255, 0, 0)
	else
		mapState.name = job.resourceName
		if player then
			editor_gui.outputMessage(stripHexCode(getPlayerName(player)) .. ' saved to map resource "' .. job.resourceName .. '".', root, 255, 0, 0)
			triggerClientEvent(player, "saveloadtest_return", player, "save", true, job.resourceName)
		end
		outputConsole("Full saving of map complete in " .. (getTickCount() - job.started) .. " ms")
	end
end

local function startSave(job)
	job.started = getTickCount()
	job.filename = (job.quick and mapState.name or job.resourceName) .. ".map"
	saving = true
	MapIO.run(writeMap, 200, function(ok, saved)
		finishSave(job, ok and saved)
	end, job)
end

function MapIO.saveTest(finished)
	startSave({resourceName = MapIO.testResource, test = true, finished = finished})
end

function quickSave(saveAs, dump, fromSaveAs)
	local client = fromSaveAs or client
	if ( client and not isPlayerAllowedToDoEditorAction(client, "save") ) then
		editor_gui.outputMessage("You don't have permissions to save the map!", client, 255, 0, 0)
		triggerClientEvent(client, "saveloadtest_return", client, "close", false)
		return
	end
	if ( isEditorSaving() ) then
		editor_gui.outputMessage("Cannot quick save while a save is in progress", client, 255, 0, 0)
		triggerClientEvent(client, "saveloadtest_return", client, "close", false)
		return
	end
	if ( isEditorOpeningResource() ) then
		editor_gui.outputMessage("Cannot quick save while a load is in progress", client, 255, 0, 0)
		triggerClientEvent(client, "saveloadtest_return", client, "close", false)
		return
	end
	if not mapState.name then
		if client then editor_gui.loadsave_getResources("saveAs", client) end
		return
	end
	startSave({
		resourceName = dump and MapIO.dumpResource or mapState.name,
		player = client, quick = true, saveAs = saveAs, dump = dump,
	})
end
addEventHandler("quickSaveResource", root, quickSave)

-- Keep the legacy middle argument for existing clients. Only the test handler starts a test.
function saveResource(resourceName, _, directory)
	if type(resourceName) ~= "string" or resourceName == "" then return false end
	if ( client and not isPlayerAllowedToDoEditorAction(client, "saveAs") ) then
		editor_gui.outputMessage ("You don't have permissions to save the map!", client,255,0,0)
		return false
	end
	if ( isEditorOpeningResource() ) then
		triggerClientEvent ( client, "saveloadtest_return", client, "save", false, resourceName,
		"You cannot save while a map is being opened" )
		return false
	end
	if ( isEditorSaving() ) then
		triggerClientEvent ( client, "saveloadtest_return", client, "save", false, resourceName,
		"You cannot save while another save or load is in progress" )
		return false
	end
	saveOrganizationalDirectory ( directory )
	if mapState.name and mapState.name:lower() == resourceName:lower() then
		return quickSave(true, false, client)
	end
	startSave({resourceName = resourceName, player = client})
end
addEventHandler("saveResource", root, saveResource)
