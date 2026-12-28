local dialog = GUIState.options

local settingsXML
local unsaved = false
local values = {}
local definitions = Options.definitions

function sx_getOptionData(name)
	local option = definitions[name]
	if not option then return false end
	if option.numeric then return tonumber(values[name]) or false end
	return values[name] or false
end

local function decode(option, text)
	if option.rows then
		for _, row in ipairs(option.rows) do
			if text == row then return row end
		end
	elseif option.min then
		local value = tonumber(text)
		if value and value == value then
			return math.max(option.min, math.min(option.max, value))
		end
	elseif text == "true" or text == "false" then
		return text == "true"
	end
	return option.default
end

-- Update known nodes in place so settings from newer editors survive.
local function persist(only)
	if not settingsXML then return end
	local failed = false
	for name, option in pairs(definitions) do
		if not only or name == only then
			local node = xmlFindChild(settingsXML, option.xml, 0) or xmlCreateChild(settingsXML, option.xml)
			local text = tostring(values[name])
			if not node then
				failed = true
			elseif xmlNodeGetValue(node) ~= text then
				if xmlNodeSetValue(node, text) then
					unsaved = true
				else
					failed = true
				end
			end
		end
	end
	if unsaved then unsaved = not xmlSaveFile(settingsXML) end
	if failed or unsaved then
		outputMessage("Could not save map editor settings.", 255, 0, 0)
	end
end

function Options.resetControls(useDefaults)
	for name, option in pairs(definitions) do
		local value = values[name]
		if useDefaults then value = option.default end
		dialog[name]:setValue(value)
	end
end

function Options.load()
	settingsXML = xmlLoadFile("settings.xml")
	if not settingsXML and not fileExists("settings.xml") then
		settingsXML = xmlCreateFile("settings.xml", "settings")
	end
	if not settingsXML then
		outputMessage("Could not open map editor settings. Using defaults.", 255, 0, 0)
	end
	for name, option in pairs(definitions) do
		local node = settingsXML and xmlFindChild(settingsXML, option.xml, 0)
		values[name] = decode(option, node and xmlNodeGetValue(node))
	end
	Options.resetControls()
	Options.apply(values, false)
	persist()
end

function Options.confirm()
	for name, option in pairs(definitions) do
		values[name] = decode(option, tostring(dialog[name]:getValue()))
	end
	Options.apply(values, true)
	persist()
end

-- The tutorial and browser can change one preference without committing the dialog.
function Options.saveControl(name)
	values[name] = dialog[name]:getValue()
	persist(name)
end
