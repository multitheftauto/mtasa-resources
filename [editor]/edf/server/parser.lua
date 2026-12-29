local convert = EDFProperties.convert
local thisResource = getThisResource()

-- Preserve the zero-based XML index used to order controls in the editor.
local function nodes(parent, tag)
	local index = -1
	return function()
		index = index + 1
		local node = xmlFindChild(parent, tag, index)
		if node then return node, index end
	end
end

local function getValidElementNodeAttribute(node, key)
	local minver = xmlNodeGetAttribute(node, "minver")
	if minver and getVersion().sortable < minver then return false end
	return xmlNodeGetAttribute(node, key)
end

local function parseType(datatype)
	local values = datatype and gettok(datatype, 2, 58)
	if values then return gettok(datatype, 1, 58), split(values, 44) end
	return datatype, nil
end

local function readFlag(node, name, previous)
	local value = xmlNodeGetAttribute(node, name)
	if value then return convert.boolean(value) end
	if previous ~= nil then return previous end
	return true
end

local function readField(node, field, index)
	field.index = index
	local datatype = xmlNodeGetAttribute(node, "type")
	if datatype then field.datatype, field.validvalues = parseType(datatype) end
	field.default = xmlNodeGetAttribute(node, "default") or field.default
	local converter = convert[field.datatype]
	if converter and field.default ~= nil then field.default = converter(field.default, field.validvalues) end
	field.description = xmlNodeGetAttribute(node, "description") or field.description
	local models = xmlNodeGetAttribute(node, "validModels")
	if models then field.validModels = split(models, ",") end
	field.persistDefault = readFlag(node, "persistDefault", field.persistDefault)
	field.required = readFlag(node, "required", field.required)
end

local function readElement(node, element)
	element.limit = tonumber(xmlNodeGetAttribute(node, "limit")) or element.limit
	for _, key in ipairs({"friendlyname", "description", "icon", "parentName", "parentDescription", "shortcut"}) do
		element[key] = xmlNodeGetAttribute(node, key) or element[key]
	end
	element.createable = readFlag(node, "createable", element.createable)
	local glued = xmlNodeGetAttribute(node, "glued")
	if glued then element.glued = convert.boolean(glued) end
	element.data = element.data or {}
	for child, index in nodes(node, "data") do
		local name = xmlNodeGetAttribute(child, "name")
		if name and string.lower(name) == "id" then
			outputDebugString("ID is not an allowed data field name.", 2)
		elseif name then
			element.data[name] = element.data[name] or {}
			readField(child, element.data[name], index)
		end
	end
	if not element.data[element.shortcut] then element.shortcut = nil end

	element.parents = element.parents or {}
	for parent in nodes(node, "parent") do
		local parentType = xmlNodeGetAttribute(parent, "type")
		if parentType then table.insert(element.parents, parentType) end
		element.parentName = element.parentName or xmlNodeGetAttribute(parent, "name")
		element.parentDescription = element.parentDescription or xmlNodeGetAttribute(parent, "description")
	end
end

local function readChildData(node, fields)
	local data = {}
	for key, field in pairs(fields) do
		local datatype = convert[field.datatype] and field.datatype or "string"
		local value
		if key == "position" or key == "rotation" then
			local prefix = key == "position" and "pos" or "rot"
			value = {
				xmlNodeGetAttribute(node, prefix.."X") or 0,
				xmlNodeGetAttribute(node, prefix.."Y") or 0,
				xmlNodeGetAttribute(node, prefix.."Z") or 0,
			}
		elseif key == "scale" then
			value = xmlNodeGetAttribute(node, key) or 1
		else
			value = xmlNodeGetAttribute(node, key) or nil
			-- Resolve !parentField! references when constructing the representation.
			if value and (value:sub(1, 1) ~= "!" or value:sub(-1) ~= "!") then
				value = convert[datatype](value)
			end
		end
		if value ~= nil then
			data[key] = value
		elseif field.default ~= nil then
			data[key] = field.default
		elseif field.required then
			outputDebugString("Value of required attribute '"..key.."' doesn't match its type ('"..datatype.."'), and there's no valid default.", 1)
			return false
		end
	end
	return data
end

local function readChildren(node, children, types, basic)
	for name, definition in pairs(types) do
		for child in nodes(node, name) do
			local data = readChildData(child, definition.data)
			if data then
				local entry = {type = name, data = data}
				if basic then entry.editorOnly = convert.boolean(xmlNodeGetAttribute(child, "editorOnly")) end
				table.insert(children, entry)
			end
		end
	end
end

local function readSetting(node, setting)
	setting.description = xmlNodeGetAttribute(node, "description") or setting.description
	setting.friendlyname = xmlNodeGetAttribute(node, "friendlyname") or setting.friendlyname
	setting.datatype = xmlNodeGetAttribute(node, "type") or setting.datatype
	setting.required = readFlag(node, "required", setting.required)
	local default = xmlNodeGetAttribute(node, "default")
	if default then
		local datatype, values = parseType(setting.datatype)
		setting.default = convert[datatype](default, values)
	end
end

function EDFServer.parseDefinition(rootNode, definition)
	definition.elements = definition.elements or {}
	local pending = {}
	for node in nodes(rootNode, "element") do
		local name = getValidElementNodeAttribute(node, "name")
		if name then
			local element = definition.elements[name] or {}
			definition.elements[name] = element
			readElement(node, element)
			element.children = element.children or {}
			table.insert(pending, {node = node, element = element})
		end
	end

	-- Resolve references after all types are known, including those declared later.
	for _, item in ipairs(pending) do
		readChildren(item.node, item.element.children, EDFServer.definitions[thisResource].elements, true)
		readChildren(item.node, item.element.children, definition.elements, false)
	end

	definition.settings = definition.settings or {}
	for node in nodes(rootNode, "setting") do
		local name = getValidElementNodeAttribute(node, "name")
		if name then
			definition.settings[name] = definition.settings[name] or {}
			readSetting(node, definition.settings[name])
		end
	end

	local serverScripts, clientScripts = {}, {}
	for node in nodes(rootNode, "script") do
		local src = getValidElementNodeAttribute(node, "src")
		if src then
			local clientScript = xmlNodeGetAttribute(node, "type") == "client"
			table.insert(clientScript and clientScripts or serverScripts, src)
		end
	end
	return serverScripts, clientScripts
end
