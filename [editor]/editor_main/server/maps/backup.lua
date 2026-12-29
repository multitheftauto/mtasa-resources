local doneTidyMapBackups = false
local mapBackupsResourceName = "editor_map_backups"

function getMapBackupResource()
	return getResourceFromName(mapBackupsResourceName) or createResource(mapBackupsResourceName)
end

function backupMapFiles(srcResourceName, files)
	if #files == 0 then return true end
	local resource = getMapBackupResource()
	if not resource then return false, "Could not open the map backup resource." end

	local time = getRealTime()
	local stem = string.format("%04d%02d%02d%02d%02d%02d_%s_", time.year + 1900, time.month + 1,
		time.monthday, time.hour, time.minute, time.second, srcResourceName)
	local prefix = ":" .. getResourceName(resource) .. "/"
	for _, filename in ipairs(files) do
		local name, index = stem .. filename, 1
		while fileExists(prefix .. name) do
			index = index + 1
			name = stem .. index .. "_" .. filename
		end
		local sourcePath = ":" .. srcResourceName .. "/" .. filename
		if fileExists(sourcePath) then
			if not fileCopy(sourcePath, prefix .. name, false) then
				return false, "Could not back up " .. sourcePath
			end
			if not insertResourceFile(resource, name, "mapbackup") then
				return false, "Could not register backup. Copy retained at " .. prefix .. name
			end
		end
	end
	if not doneTidyMapBackups then
		doneTidyMapBackups = true
		tidyMapBackups()
	end
	return true
end

function tidyMapBackups()

    -- Limits
    local maxNumUniqueDays = 7
    local minNumFiles = 30
    local maxNumFiles = 300

	local backupResource = getMapBackupResource()

    local files = getResourceFiles( backupResource, "mapbackup" )
    if files then
        table.sort( files )
        local numDates, numFiles, prevDate = 0, 0, 0
        for i=#files,1,-1 do
            local backupFilename = files[i]
            local date = backupFilename:sub(1, 8)
            if date ~= prevDate then
                prevDate = date
                numDates = numDates + 1
            end
            numFiles = numFiles + 1

            -- Check limits
            if numFiles > minNumFiles and
                  ( numDates > maxNumUniqueDays
                 or numFiles > maxNumFiles ) then
                    removeEditorResourceFile( backupResource, backupFilename, "mapbackup" )
            end
        end
    end
end
