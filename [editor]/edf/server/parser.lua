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

-- Get the required attribute for the item, if it passes the minimum version check
local function getValidElementNodeAttribute(node,key)
	--check the element has a defined type key
	local value = xmlNodeGetAttribute(node,key)
	if value then
		--check the element is supported by the server version
		local minver = xmlNodeGetAttribute(node,"minver")
		if not minver or getVersion().sortable >= minver then
			return value
		end
	end
	return false
end

local function readFlag(node, name)
	local value = xmlNodeGetAttribute(node, name)
	if value then return convert.boolean(value) end
	return true
end

local function readField(node, field, index)
	field.index = index
	local datatype = xmlNodeGetAttribute(node, "type") or field.datatype
	local values = datatype and gettok(datatype, 2, 58)
	field.datatype = values and gettok(datatype, 1, 58) or datatype
	field.validvalues = values and split(values, 44) or nil
	field.default = xmlNodeGetAttribute(node, "default") or field.default
	local converter = convert[field.datatype]
	if converter then field.default = converter(field.default, field.validvalues) end
	field.description = xmlNodeGetAttribute(node, "description") or field.description
	local models = xmlNodeGetAttribute(node, "validModels")
	if models then field.validModels = split(models, ",") end
	field.persistDefault = readFlag(node, "persistDefault")
	field.required = readFlag(node, "required")
end

local function readElement(node, element)
	element.limit = tonumber(xmlNodeGetAttribute(node, "limit")) or element.limit
	for _, key in ipairs({"friendlyname", "description", "icon", "parentName", "parentDescription", "shortcut"}) do
		element[key] = xmlNodeGetAttribute(node, key) or element[key]
	end
	element.createable = convert.boolean(xmlNodeGetAttribute(node, "createable") or true)
	element.glued = convert.boolean(xmlNodeGetAttribute(node, "glued")) or element.glued
	element.data = element.data or {}
	local validShortcut = false
	for child, index in nodes(node, "data") do
		local name = xmlNodeGetAttribute(child, "name")
		if name and string.lower(name) == "id" then
			outputDebugString("ID is not an allowed data field name.", 2)
		elseif name then
			element.data[name] = element.data[name] or {}
			readField(child, element.data[name], index)
			if name == element.shortcut then validShortcut = true end
		end
	end
	if not validShortcut then element.shortcut = nil end

	element.parents = element.parents or {}
	for parent in nodes(node, "parent") do
		local parentType = xmlNodeGetAttribute(parent, "type")
		if parentType then table.insert(element.parents, parentType) end
		element.parentName = element.parentName or xmlNodeGetAttribute(parent, "name")
		element.parentDescription = element.parentDescription or xmlNodeGetAttribute(parent, "description")
	end
end

--Reads data for an EDF child from its xmlnode, using dataFields as the definition
local function readChildData(node, dataFields)
	local childData = {}

	for dataField, fieldProperties in pairs(dataFields) do
		local datatype = fieldProperties.datatype

		-- if we don't have a conversion function for this datatype, default to string
		if not convert[datatype] then
			datatype = "string"
		end

		-- get the default value
		local default = fieldProperties.default

		-- get the actual value (make it nil, not false, if not present)
		local value
		if dataField == "position" then
			value = {}
			value[1] = xmlNodeGetAttribute(node, "posX") or 0
			value[2] = xmlNodeGetAttribute(node, "posY") or 0
			value[3] = xmlNodeGetAttribute(node, "posZ") or 0
		elseif dataField == "rotation" then
			value = {}
			value[1] = xmlNodeGetAttribute(node, "rotX") or 0
			value[2] = xmlNodeGetAttribute(node, "rotY") or 0
			value[3] = xmlNodeGetAttribute(node, "rotZ") or 0
		elseif dataField == "scale" then
			value = xmlNodeGetAttribute(node, "scale") or 1
		else
			value = xmlNodeGetAttribute(node, dataField) or nil
			if value then
				-- if it isn't prefixed and suffixed with !s
				-- (that is, it won't be inherited from the parent element), convert it
				if string.sub(value,1,1) ~= '!' or string.sub(value, -1) ~= '!' then
					value = convert[datatype](value)
				end
			end
		end

		if value ~= nil then
			-- if we could convert it, just store the value
			childData[dataField] = value
		elseif default then
			-- if we couldn't, but there is a default, use it
			childData[dataField] = default
		elseif fieldProperties.required then
			-- if valid and default weren't valid and it's required, we have to stop here
			outputDebugString("Value of required attribute '"..dataField.."' doesn't match its type ('"..datatype.."'), and there's no valid default.",1)
			return false
		end
	end

	return childData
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
	setting.required = readFlag(node, "required")
	local default = xmlNodeGetAttribute(node, "default")
	setting.default = nil
	if default then
		local values = gettok(setting.datatype, 2, 58)
		local datatype = values and gettok(setting.datatype, 1, 58) or setting.datatype
		setting.default = convert[datatype](default, values and split(values, 44) or nil)
	end
end

function EDFServer.parseDefinition(rootNode, definition)
	definition.elements = {}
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

	definition.settings = {}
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
