local mapState = EditorState.map

local function newer(a, b)
	if not a or not b then return a or b end
	local parts = b:gmatch("%d+")
	for number in a:gmatch("%d+") do
		local left, right = tonumber(number), tonumber(parts() or "0")
		if left ~= right then return left > right and a or b end
	end
	return b
end

local function syncMapMinVersion(xml, original)
	local meta = xmlLoadFile("meta.xml")
	local versions = {}
	for _, document in ipairs({xml, original ~= xml and original, meta}) do
		local node = document and xmlFindChild(document, "min_mta_version", 0)
		if node then
			local both = xmlNodeGetAttribute(node, "both")
			for _, side in ipairs({"client", "server"}) do
				versions[side] = newer(newer(versions[side], both), xmlNodeGetAttribute(node, side) or nil)
			end
		end
	end
	if meta then xmlUnloadFile(meta) end
	local old = xmlFindChild(xml, "min_mta_version", 0)
	if old then xmlDestroyNode(old) end
	if next(versions) then
		local node = xmlCreateChild(xml, "min_mta_version")
		for side, value in pairs(versions) do xmlNodeSetAttribute(node, side, value) end
	end
end

function MapIO.writeMetadata(xml, extraNodes, resource, filename, test, sourceName)
	if not resource then return false end
	local original = xml
	if sourceName then
		original = xmlLoadFile(":" .. sourceName .. "/meta.xml")
		if not original then return false end
	end
	local current, defaults = mapState.settings, mapState.defaults
	syncMapMinVersion(xml, original)
	-- Preserve visibility prefixes and attributes from the source, never the Save As destination.
	local attributes = {}
	local reuseSettings = getResourceName(resource) ~= MapIO.dumpResource
	local oldSettings = xmlFindChild(original, "settings", 0)
	if oldSettings then
		for _, node in ipairs(xmlNodeGetChildren(oldSettings)) do
			local name = xmlNodeGetAttribute(node, "name")
			if reuseSettings and name and xmlNodeGetName(node) == "setting" then
				attributes["#" .. name:gsub("^[#*@]", "")] = xmlNodeGetAttributes(node)
			end
		end
		if original == xml then xmlDestroyNode(oldSettings) end
	end
	local previous = xmlFindChild(original, "info", 0)
	local info = previous and xmlNodeGetAttributes(previous) or {}
	if original ~= xml then
		local oop = xmlFindChild(original, "oop", 0)
		if oop then xmlNodeSetValue(xmlCreateChild(xml, "oop"), xmlNodeGetValue(oop)) end
		xmlUnloadFile(original)
	elseif previous then
		xmlDestroyNode(previous)
	end

	local infoNode = xmlCreateChild(xml, "info")
	info.author, info.type, info.name = current.metaAuthor, "map", current.metaName
	info.description, info.version = current.metaDescription, current.metaVersion
	info.gamemodes = table.concat(current.addedGamemodes or {}, ",")
	if test then
		info["edf:represent"] = "false"
	end
	for attributeName, attributeValue in pairs(info) do
		if attributeValue ~= "" then
			xmlNodeSetAttribute(infoNode, attributeName, attributeValue)
		end
	end

	--Add the actual map
	local mapNode = xmlCreateChild ( xml, "map" )
	xmlNodeSetAttribute ( mapNode, "src", filename )
	xmlNodeSetAttribute ( mapNode, "dimension", "0" )

	local settings = {
		["#time"] = (current.timeHour or defaults.timeHour)..":"..(current.timeMinute or defaults.timeMinute),
		["#cloudsenabled"] = toJSON(current.cloudsenabled == false and 0 or 1),
		["#gravity"] = toJSON(tonumber(current.gravity or defaults.gravity)),
		["#removeMapElementData"] = toJSON(current.removeMapElementData == true),
	}
	for _, key in ipairs({"gamespeed", "weather", "waveheight", "locked_time", "useLODs", "minplayers", "maxplayers"}) do
		settings["#"..key] = toJSON(current[key] or defaults[key])
	end

	-- Keep loaded settings that have no editor control, then overlay edited rows.
	for key, value in pairs(current.newSettings or {}) do
		local name = "#" .. key
		if settings[name] == nil then
			local originalSetting = attributes[name]
			settings[name] = originalSetting and originalSetting.value or toJSON(value)
		end
	end
	for row, value in pairs(current.gamemodeSettings or {}) do
		local field = current.rowData and current.rowData[row]
		if field and field.internalName then settings["#" .. field.internalName] = toJSON(value) end
	end
	-- An EDF can load before anyone opens the settings dialog.
	for _, definition in pairs(EditorState.definitions.loaded) do
		for key, field in pairs(definition.settings or {}) do
			local name = "#" .. key
			if settings[name] == nil and field.default ~= nil then settings[name] = toJSON(field.default) end
		end
	end

	-- Clear old overrides when the corresponding input is blank.
	settings["#rainlevel"] = current.rainlevel and toJSON(current.rainlevel) or nil
	settings["#sunsize"] = current.sunsize and toJSON(current.sunsize) or nil
	settings["#moonsize"] = current.moonsize and toJSON(current.moonsize) or nil

	--get the settings node or create one if it doesn't exist
	local settingsNode = xmlCreateChild(xml, "settings")

	--dump the settings there
	for settingName, settingValue in pairs(settings) do
		local settingNode = xmlCreateChild(settingsNode, "setting")
		local data = attributes[settingName] or {name = settingName}
		data.value = settingValue
		for key, value in pairs(data) do xmlNodeSetAttribute(settingNode, key, value) end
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
	end
	return xmlSaveFile(xml), info
end
