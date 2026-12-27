local mapState = EditorState.map

local function syncMapMinVersion(mapXml)
	local metaFile = xmlLoadFile("meta.xml")

	if not metaFile then
		return false
	end

	local editorMinVer = xmlFindChild(metaFile, "min_mta_version", 0)

	if editorMinVer then
		local mapVersionNode = xmlFindChild(mapXml, "min_mta_version", 0) or xmlCreateChild(mapXml, "min_mta_version")

		if mapVersionNode then
			local clientMinVer = xmlNodeGetAttribute(editorMinVer, "client")
			local serverMinVer = xmlNodeGetAttribute(editorMinVer, "server")

			if clientMinVer then
				xmlNodeSetAttribute(mapVersionNode, "client", clientMinVer)
			end

			if serverMinVer then
				xmlNodeSetAttribute(mapVersionNode, "server", serverMinVer)
			end
		end
	end

	xmlUnloadFile(metaFile)

	return true
end

function MapIO.writeMetadata( xml, extraNodes, resource, filename, test )
	if not resource then
		return false
	end

	local dimension = 0
	extraNodes = extraNodes or {}

	-- Fetch min_mta_version from editor_main meta.xml

	syncMapMinVersion(xml)

	--Add OOP support
	--[[local oopNode = xmlCreateChild(xml, "oop")
	xmlNodeSetValue(oopNode, "true")]]

	--[[ info tag ]]--
	local infoNode = xmlCreateChild(xml, "info")

	local info = {}
	info.author = mapState.settings.metaAuthor
	info.type = "map"
	info.gamemodes = table.concat(mapState.settings.addedGamemodes or {},",")
	info.name = mapState.settings.metaName
	info.description = mapState.settings.metaDescription
	info.version = mapState.settings.metaVersion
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
	xmlNodeSetAttribute ( mapNode, "dimension", tostring(dimension) )

	--[[ mapmanager settings ]]--
	local settings = {}

	settings["#time"] = (mapState.settings.timeHour or mapState.defaults.timeHour)..":"..(mapState.settings.timeMinute or mapState.defaults.timeMinute)
	settings["#gamespeed"] = toJSON(mapState.settings.gamespeed or mapState.defaults.gamespeed)
	settings["#gravity"] = toJSON(tonumber(mapState.settings.gravity or mapState.defaults.gravity)) --!FIXME
	settings["#weather"] = toJSON(mapState.settings.weather or mapState.defaults.weather)
	settings["#waveheight"] = toJSON(mapState.settings.waveheight or mapState.defaults.waveheight)
	settings["#locked_time"] = toJSON(mapState.settings.locked_time or mapState.defaults.locked_time)
	settings["#useLODs"] = toJSON(mapState.settings.useLODs or mapState.defaults.useLODs)
	settings["#removeMapElementData"] = toJSON(mapState.settings.removeMapElementData == true)
	settings["#minplayers"] = toJSON(mapState.settings.minplayers or mapState.defaults.minplayers)
	settings["#maxplayers"] = toJSON(mapState.settings.maxplayers or mapState.defaults.maxplayers)

	-- Add any gamemode settings to the info table
	if ( mapState.settings.gamemodeSettings and #mapState.settings.gamemodeSettings > 0 ) then

		for row, value in pairs(mapState.settings.gamemodeSettings) do
			local data = mapState.settings.rowData[row].internalName
			settings['#'..data] = toJSON(value)
		end
	else -- Try currentMapSettings.newSettings
		for row, value in pairs(mapState.settings.newSettings or {}) do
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
	for fileType,files in pairs(extraNodes) do
		for key,attr in ipairs(files) do
			local fileNode = xmlCreateChild(xml,fileType)
			for attributeName,attributeValue in orderedPairs(attr) do
				xmlNodeSetAttribute(fileNode, attributeName, attributeValue)
			end
		end
	end

	--Add the mapEditorScriptingExtension scripts to meta
	local scriptName = "mapEditorScriptingExtension_s.lua"
	local foundScriptInMeta = false
	for i, child in ipairs(xmlNodeGetChildren(xml)) do
		if (xmlNodeGetAttribute(child, "src") == scriptName) then
			foundScriptInMeta = true
			break
		end
	end
	if (not foundScriptInMeta) then
		local scriptNode = xmlCreateChild(xml, "script")
		xmlNodeSetAttribute(scriptNode, "src", scriptName)
		xmlNodeSetAttribute(scriptNode, "type", "server")
	end

	scriptName = "mapEditorScriptingExtension_c.lua"
	foundScriptInMeta = false
	for i, child in ipairs(xmlNodeGetChildren(xml)) do
		if (xmlNodeGetAttribute(child, "src") == scriptName) then
			foundScriptInMeta = true
			break
		end
	end
	if (not foundScriptInMeta) then
		local scriptNode = xmlCreateChild(xml, "script")
		xmlNodeSetAttribute(scriptNode, "src", scriptName)
		xmlNodeSetAttribute(scriptNode, "type", "client")
		xmlNodeSetAttribute(scriptNode, "validate", "false")
	end
	fileCopy("client/"..scriptName, ":"..getResourceName(resource).."/"..scriptName, true)

	return xmlSaveFile(xml)
end
