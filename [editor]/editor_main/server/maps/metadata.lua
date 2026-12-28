local mapState = EditorState.map

local function syncMapMinVersion(mapXml)
	local meta = xmlLoadFile("meta.xml")
	if not meta then return end
	local version = xmlFindChild(meta, "min_mta_version", 0)
	if version then
		local node = xmlFindChild(mapXml, "min_mta_version", 0) or xmlCreateChild(mapXml, "min_mta_version")
		for _, side in ipairs({"client", "server"}) do
			local value = xmlNodeGetAttribute(version, side)
			if node and value then xmlNodeSetAttribute(node, side, value) end
		end
	end
	xmlUnloadFile(meta)
end

function MapIO.writeMetadata( xml, extraNodes, resource, filename, test )
	if not resource then
		return false
	end

	local current, defaults = mapState.settings, mapState.defaults
	syncMapMinVersion(xml)

	local infoNode = xmlCreateChild(xml, "info")
	local info = {
		author = current.metaAuthor, type = "map", name = current.metaName,
		description = current.metaDescription, version = current.metaVersion,
		gamemodes = table.concat(current.addedGamemodes or {}, ","),
	}
	if test then
		info["edf:represent"] = "false"
	end
	for attributeName, attributeValue in pairs(info) do
		if attributeValue ~= "" then
			xmlNodeSetAttribute(infoNode, attributeName, attributeValue)
			setResourceInfo ( resource, attributeName, attributeValue )
		end
	end

	--Add the actual map
	local mapNode = xmlCreateChild ( xml, "map" )
	xmlNodeSetAttribute ( mapNode, "src", filename )
	xmlNodeSetAttribute ( mapNode, "dimension", "0" )

	local settings = {
		["#time"] = (current.timeHour or defaults.timeHour)..":"..(current.timeMinute or defaults.timeMinute),
		["#gravity"] = toJSON(tonumber(current.gravity or defaults.gravity)),
		["#removeMapElementData"] = toJSON(current.removeMapElementData == true),
	}
	for _, key in ipairs({"gamespeed", "weather", "waveheight", "locked_time", "useLODs", "minplayers", "maxplayers"}) do
		settings["#"..key] = toJSON(current[key] or defaults[key])
	end

	-- Grid rows can be sparse when optional settings have no value.
	if current.gamemodeSettings and next(current.gamemodeSettings) then
		for row, value in pairs(current.gamemodeSettings) do
			local data = current.rowData[row].internalName
			settings['#'..data] = toJSON(value)
		end
	else -- Try currentMapSettings.newSettings
		for row, value in pairs(current.newSettings or {}) do
			-- Loaded settings also contain the old values of the editor controls.
			local name = '#'..row
			if settings[name] == nil then
				settings[name] = toJSON(value)
			end
		end
	end

	--get the settings node or create one if it doesn't exist
	local settingsNode = xmlCreateChild(xml, "settings")

	--dump the settings there
	for settingName, settingValue in pairs(settings) do
		local settingNode = xmlCreateChild(settingsNode, "setting")
		xmlNodeSetAttribute(settingNode, "name", settingName)
		xmlNodeSetAttribute(settingNode, "value", settingValue)
	end

	--Add any copied files to meta as well
	for fileType,files in pairs(extraNodes or {}) do
		for key,attr in ipairs(files) do
			local fileNode = xmlCreateChild(xml,fileType)
			for attributeName,attributeValue in orderedPairs(attr) do
				xmlNodeSetAttribute(fileNode, attributeName, attributeValue)
			end
		end
	end

	local existing = {}
	for _, child in ipairs(xmlNodeGetChildren(xml)) do
		local src = xmlNodeGetAttribute(child, "src")
		if src then existing[src] = true end
	end
	for _, side in ipairs({"server", "client"}) do
		local name = "mapEditorScriptingExtension_"..side:sub(1, 1)..".lua"
		if not existing[name] then
			local node = xmlCreateChild(xml, "script")
			xmlNodeSetAttribute(node, "src", name)
			xmlNodeSetAttribute(node, "type", side)
			if side == "client" then xmlNodeSetAttribute(node, "validate", "false") end
		end
		if side == "client" then fileCopy("client/"..name, ":"..getResourceName(resource).."/"..name, true) end
	end
	return xmlSaveFile(xml)
end
