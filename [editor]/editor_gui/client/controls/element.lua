-- Element references and model IDs both use a read-only field and a browser.
local function createBrowserField(self, info, text, clearable)
	local gui = self.GUI
	local editWidth = info.width * (info.editWidth or 0.5)
	local x = info.x + editWidth
	gui.editField = guiCreateEdit(info.x, info.y, editWidth, info.height, text, info.relative, info.parent)
	guiEditSetReadOnly(gui.editField, true)
	if clearable then
		local clearWidth = info.width * 0.2
		gui.clearButton = guiCreateButton(x, info.y, clearWidth, info.height, "X", info.relative, info.parent)
		x = x + clearWidth
		self:addHandler("onClientGUIClick", gui.clearButton, function(control) control:setValue(nil) end)
	end
	local buttonWidth = info.width * (info.buttonWidth or (clearable and 0.3 or 0.5))
	gui.launchBrowserButton = guiCreateButton(x, info.y, buttonWidth, info.height, "Browse", info.relative, info.parent)
	self:addHandler("onClientGUIClick", gui.launchBrowserButton, function(control) control:focus(false) end)
end

local element = {
	default = {x = 0, y = 0, width = 200, height = 23, relative = false},
}
editingControl.register("element", element)

function element:constructor(info)
	createBrowserField(self, info, "<none>", true)
	self:setFilter(info.validvalues or info.types, info.ignoredElements)
	self:setValue(info.value)
	return self
end

function element:setFilter(types, ignored)
	if type(types) == "string" then types = {types} end
	self.types = types and #types > 0 and types or nil
	self.ignoredElements = ignored
end

function element:setValue(value)
	local text = "<none>"
	if value then
		if type(value) == "string" then value = getElementByID(value) end
		if not isElement(value) then return false end
		local kind = getElementType(value)
		if self.types then
			local creator = edf.edfGetCreatorResource(value)
			local resource = creator and getResourceName(creator)
			if not GUIState.currentElements.allowsType(self.types, kind, resource) then return false end
		end
		text = kind .. ":" .. (getElementID(value) or "<no id>")
	end
	self.value = value or nil
	guiSetText(self.GUI.editField, text)
	self:callChangeHandlers()
	return true
end

function element:getValue()
	return self.value
end

function element:focus()
	local camera = {getCameraMatrix()}
	local button = self.GUI.launchBrowserButton
	showCurrentBrowser(self.types, self.ignoredElements, nil, nil, function(selected)
		setCameraMatrix(unpack(camera))
		if not isElement(button) then return end
		triggerEvent("onClientControlBrowserClose", button)
		if selected then self:setValue(selected) end
	end)
	triggerEvent("onClientControlBrowserLaunch", button)
end

local catalog = {
	default = {x = 0, y = 0, width = 200, height = 23, relative = false, value = ""},
}
editingControl.register("catalogID", catalog)
for _, name in ipairs({"objectID", "vehicleID", "skinID"}) do
	editingControl.shortcut(name, catalog)
end

function catalog:constructor(info)
	assert(type(info.type) == "string", "Expected a catalog type")
	self.IDType = info.type
	local value = info.value
	if isElement(value) then value = getElementID(value) or "" end
	createBrowserField(self, info, tostring(value))
	return self
end

function catalog:setValue(value)
	local result = guiSetText(self.GUI.editField, tostring(value or ""))
	self:callChangeHandlers()
	return result
end

function catalog:getValue()
	local text = guiGetText(self.GUI.editField)
	return tonumber(text) or text
end

function catalog:focus(rememberLast)
	local button = self.GUI.launchBrowserButton
	local original = self:getValue()
	local function finish(_, category, model, cancelled)
		if not isElement(button) then return end
		self.category, self.cancelled = category, cancelled
		self:setValue(cancelled and original or model)
		if isElement(button) then triggerEvent("onClientControlBrowserClose", button) end
	end
	if startBrowser(self.IDType, finish, self.category, tonumber(original), rememberLast ~= false) then
		self.cancelled = nil
		triggerEvent("onClientControlBrowserLaunch", button)
	end
end
