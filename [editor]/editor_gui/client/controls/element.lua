local element = {
	default = {x = 0, y = 0, width = 200, height = 23, relative = false},
}
editingControl.register("element", element)

function element:constructor(info)
	local width = info.width
	local gui = self.GUI
	gui.editField = guiCreateEdit(info.x, info.y, width * 0.5, info.height, "<none>", info.relative, info.parent)
	guiEditSetReadOnly(gui.editField, true)
	gui.clearButton = guiCreateButton(info.x + width * 0.5, info.y, width * 0.2, info.height, "X", info.relative, info.parent)
	gui.launchBrowserButton = guiCreateButton(info.x + width * 0.7, info.y, width * 0.3, info.height, "Browse", info.relative, info.parent)
	self:setFilter(info.validvalues or info.types, info.ignoredElements)
	self:setValue(info.value)
	self:addHandler("onClientGUIClick", gui.clearButton, function(control) control:setValue(nil) end)
	self:addHandler("onClientGUIClick", gui.launchBrowserButton, self.focus)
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
		self:setValue(selected)
	end)
	triggerEvent("onClientControlBrowserLaunch", button)
end
