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
	if job.quick and not resource and not job.dump then return false, "Map resource not found." end
	if resource and not job.quick and not mapmanager.isMap(resource) then
		return false, "You cannot overwrite non-map resources."
	end
	if not resource then
		local directory = get("mapResourceOrganizationalDirectory")
		if directory and directory ~= "none" and directory:match("^%[([%w_%-]+)%]$") then
			resource = createResource(job.resourceName, directory)
		else
			resource = createResource(job.resourceName)
		end
		if not resource then
			return false, "Could not create resource. The resource directory may already exist or be invalid."
		end
		job.created = resource
		return resource
	end

	-- Quick saves replace only map files. Save As replaces the destination's contents.
	for _, fileType in ipairs(job.quick and {"map"} or fileTypes) do
		local files, reason = getResourceFiles(resource, fileType)
		if not files then
			if reason == "no resource" then refreshResources(false) end
			return false, "Could not overwrite " .. job.resourceName .. ": " .. tostring(reason)
		end
		if fileType == "map" and not job.dump then
			local ok, backupError = backupMapFiles(job.resourceName, files)
			if not ok then return false, backupError end
		end
		for _, path in ipairs(files) do
			job.obsolete[path:lower()] = path
		end
	end
	return resource
end

-- Never edit a live file while generating its replacement. Keep each original
-- beside it until the entire batch (including meta.xml) has been installed.
local function stage(job, name)
	local path = job.prefix .. name
	local temp = path .. job.suffix
	if fileExists(temp) then return false end
	job.obsolete[name:lower()] = nil
	table.insert(job.files, {path = path, temp = temp})
	return temp
end

local function stageExtras(job, source, nodes)
	for _, kind in ipairs(fileTypes) do
		if kind ~= "map" then
			local paths, attributes = getResourceFiles(source, kind)
			if not paths then return false end
			nodes[kind] = {}
			for _, name in ipairs(paths) do
				if name ~= "mapEditorScriptingExtension_s.lua" and name ~= "mapEditorScriptingExtension_c.lua" then
					if not job.copied[name] then
						if not job.obsolete[name:lower()] and fileExists(job.prefix .. name) then return false end
						local temp = stage(job, name)
						if not temp or not fileCopy(":"..getResourceName(source).."/"..name, temp, false) then return false end
						job.copied[name] = true
					end
					local data = attributes[name]
					data.src = name
					table.insert(nodes[kind], data)
				end
			end
		end
	end
	return true
end

local function install(job)
	for _, file in ipairs(job.files) do
		if fileExists(file.path) then
			local backup = file.path .. job.suffix .. ".old"
			if fileExists(backup) or not fileRename(file.path, backup) then return false end
			file.backup = backup
		end
		if file.temp then
			if not fileRename(file.temp, file.path) then return false end
			file.installed = true
		end
	end
	return true
end

local function cleanup(job, saved)
	for i = #job.files, 1, -1 do
		local file = job.files[i]
		if file.temp and fileExists(file.temp) then fileDelete(file.temp) end
		if not saved and file.installed and not fileDelete(file.path) and not file.backup then
			job.reason = "Map recovery needed: could not remove incomplete file " .. file.path
			outputDebugString(job.reason, 1)
		end
		if file.backup then
			if saved then
				fileDelete(file.backup)
			elseif not fileRename(file.backup, file.path) then
				job.created = nil -- Keep the recovery copy.
				job.reason = "Map recovery needed: original retained at " .. file.backup
				outputDebugString(job.reason, 1)
			end
		end
	end
	if not saved and job.created and getResourceFromName(job.resourceName) == job.created then
		if not deleteResource(job.created) then
			job.reason = (job.reason or "Save failed.") .. " Could not remove the incomplete resource " .. job.resourceName .. "."
		end
	end
end

local function writeMap(job)
	local resource, reason = prepareResource(job)
	if not resource then
		job.reason = reason
		return false
	end
	job.prefix = ":" .. getResourceName(resource) .. "/"
	job.suffix = ".editor-" .. job.started .. ".tmp"

	job.reason = "Could not write " .. job.filename
	local map = stage(job, job.filename)
	if not map then return false end
	job.xml = xmlCreateFile(map, "map")
	if not job.xml then return false end
	if MapIO.writeElements(job.xml, job.started) == false then
		job.reason = "A map element has a missing parent or a parent loop. Correct the parent links before saving."
		return false
	end
	if not xmlSaveFile(job.xml) then return false end
	xmlUnloadFile(job.xml)
	job.xml = nil

	job.reason = "Could not copy the map files."
	local extraNodes = {}
	local sourceName = not job.quick and mapState.name ~= job.resourceName and mapState.name
	if sourceName then
		if not stageExtras(job, getResourceFromName(sourceName), extraNodes) then return false end
	end
	local server = stage(job, "mapEditorScriptingExtension_s.lua")
	local clientScript = stage(job, "mapEditorScriptingExtension_c.lua")
	if not server or not clientScript or not MapIO.writeScriptingExtension(server)
		or not fileCopy("client/mapEditorScriptingExtension_c.lua", clientScript, false) then return false end

	job.reason = "Could not save the map metadata."
	for _, name in pairs(job.obsolete) do
		table.insert(job.files, {path = job.prefix .. name})
	end
	local meta = stage(job, "meta.xml")
	if not meta or not fileCopy(job.prefix.."meta.xml", meta, false) then return false end
	job.xml = xmlLoadFile(meta)
	if not job.xml then return false end
	local old = clearResourceMeta(job.xml, job.quick, not job.test)
	local saved, info = MapIO.writeMetadata(job.xml, extraNodes, resource, job.filename, job.test, sourceName)
	if not saved then return false end
	xmlUnloadFile(job.xml)
	job.xml = nil

	job.reason = "Could not replace the map files."
	if not install(job) then return false end
	for key in pairs(old) do
		if not info[key] or info[key] == "" then setResourceInfo(resource, key, false) end
	end
	for key, value in pairs(info) do
		if value ~= "" then setResourceInfo(resource, key, value, false) end
	end
	return true
end

local function finishSave(job, saved)
	saving = false
	if job.xml then xmlUnloadFile(job.xml) end
	cleanup(job, saved)
	if job.test then
		job.finished(saved)
		return
	end

	local player = isElement(job.player) and job.player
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
		if job.dump or not player then return end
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
	job.files, job.obsolete, job.copied = {}, {}, {}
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
	local client = not dump and (fromSaveAs or client)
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
	if not dump and (not mapState.name or mapState.name == MapIO.dumpResource) then
		if client then editor_gui.loadsave_getResources("saveAs", client) end
		return
	end
	startSave({
		resourceName = dump and MapIO.dumpResource or mapState.name,
		player = client, quick = true, saveAs = saveAs, dump = dump,
	})
end
addEventHandler("quickSaveResource", root, function() quickSave() end)

-- Keep the legacy middle argument for existing clients. Only the test handler starts a test.
function saveResource(resourceName, _, directory)
	if type(resourceName) ~= "string" or resourceName == "" then return false end
	if resourceName:lower() == MapIO.dumpResource or resourceName:lower() == MapIO.testResource then
		triggerClientEvent(client, "saveloadtest_return", client, "save", false, resourceName,
			"This resource name is reserved for editor backups and testing.")
		return false
	end
	if ( client and not isPlayerAllowedToDoEditorAction(client, "saveAs") ) then
		triggerClientEvent(client, "saveloadtest_return", client, "save", false, resourceName,
			"You don't have permissions to save the map!")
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
