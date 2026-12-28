-- Edit fields share one change handler so listeners only see the cleaned value.
local function cleanNumber(self, text)
	local value = tonumber(text)
	if not value or self.name ~= "number" then
		local sign = text:sub(1, 1) == "-" and "-" or ""
		if self.name == "number" then
			local digits = text:gsub("[^%d.]", "")
			local whole, fraction = digits:match("^(%d*%.?)(.*)$")
			text = sign .. whole .. fraction:gsub("%.", "")
		else
			text = sign .. text:gsub("%D", "")
		end
		value = tonumber(text)
	end
	if not value then return text end
	if self.min and value < self.min then return tostring(self.min) end
	if self.name == "natural" and value < 0 then
		value, text = -value, text:sub(2)
	end
	if self.max and value > self.max then return tostring(self.max) end
	return text
end

local function cleanPlate(_, text)
	return text:gsub("[^%d%a ]", ""):upper()
end

local function changed(self)
	if self.cleaning then return end
	if self.clean then
		local field = self.GUI.editField
		local text = guiGetText(field)
		local clean = self:clean(text)
		if clean ~= text then
			self.cleaning = true
			guiSetText(field, clean)
			self.cleaning = false
		end
	end
	self:callChangeHandlers()
end

local function createEdit(self, info)
	local field = guiCreateEdit(info.x, info.y, info.width, info.height, tostring(info.value or ""), info.relative, info.parent)
	self.GUI.editField = field
	if self.clean == cleanNumber and info.maxLength then guiEditSetMaxLength(field, info.maxLength) end
	self.min, self.max = info.min, info.max
	if info.enabled == false then self:disable() end
	self:addHandler("onClientGUIChanged", field, changed)
	return self
end

local function registerEdit(name, clean)
	local numeric = clean == cleanNumber
	editingControl.register(name, {
		default = {x = 0, y = 0, width = 200, height = 23, relative = false, value = "", maxLength = numeric and 10},
		constructor = createEdit,
		clean = clean,
		setValue = function(self, value)
			return guiSetText(self.GUI.editField, tostring(value or ""))
		end,
		getValue = function(self)
			local text = guiGetText(self.GUI.editField)
			if numeric then return tonumber(cleanNumber(self, text)) end
			return text
		end,
		enable = function(self) return guiSetEnabled(self.GUI.editField, true) end,
		disable = function(self) return guiSetEnabled(self.GUI.editField, false) end,
		isEnabled = function(self) return guiGetEnabled(self.GUI.editField) end,
		focus = function(self)
			setCursorPosition(self:screenPosition(self.GUI.editField))
		end,
	})
end

registerEdit("number", cleanNumber)
registerEdit("integer", cleanNumber)
registerEdit("natural", cleanNumber)
registerEdit("string")
registerEdit("plate", cleanPlate)

editingControl.register("boolean", {
	default = {x = 0, y = 0, width = 200, height = 23, relative = false, label = "", value = false},
	constructor = function(self, info)
		self.GUI.checkbox = guiCreateCheckBox(info.x, info.y, info.width, info.height, info.label, info.value, info.relative, info.parent)
		self:addHandler("onClientGUIMouseDown", self.GUI.checkbox, function(control, _, state)
			if state == "up" then control:callChangeHandlers() end
		end)
		return self
	end,
	setValue = function(self, value)
		local result = guiCheckBoxSetSelected(self.GUI.checkbox, value)
		self:callChangeHandlers()
		return result
	end,
	getValue = function(self)
		return guiCheckBoxGetSelected(self.GUI.checkbox)
	end,
	setPosition = function(self, x, y, relative)
		return guiSetPosition(self.GUI.checkbox, x, y, relative)
	end,
	focus = function(self)
		setCursorPosition(self:screenPosition(self.GUI.checkbox))
	end,
})
