editingControl.register("catalogID", {
	default = {
		x = 0,
		y = 0,
		width = 200,
		height = 23,
		relative = false,
		editWidth = .5,
		buttonWidth = .5,
		value = "",
	},
	constructor = function( self, info )
		local typeParameterDatatype = type(info.type)
		if typeParameterDatatype ~= "string" then
			error("Catalog type string expected in 'type' parameter, got "..typeParameterDatatype..".", 2)
		end

		self.IDType = info.type

		if isElement(info.value) then
			info.value = getElementID( info.value ) or ""
		else
			info.value = tostring( info.value )
		end

		local editWidth = info.width * info.editWidth
		local buttonWidth = info.width * info.buttonWidth
		self.GUI.editField = guiCreateEdit( info.x, info.y, editWidth, info.height, info.value, info.relative, info.parent )
		self.GUI.launchBrowserButton = guiCreateButton( info.x  + editWidth, info.y, buttonWidth, info.height, "Browse", info.relative, info.parent )

		guiEditSetReadOnly(self.GUI.editField, true)

		self:addHandler( "onClientGUIClick", self.GUI.launchBrowserButton, self.launchCatalogBrowser )

		return self
	end,
	setValue = function( self, value )
		local ret = guiSetText(self.GUI.editField, tostring(value))
		self:callChangeHandlers()
		return ret
	end,
	getValue = function( self )
		local stringValue = guiGetText(self.GUI.editField)
		return tonumber(stringValue) or stringValue
	end,
	launchCatalogBrowser = function( self, autoSet )
		local callback = function( categoryType, chosenCategory, chosenModel, cancelled)
			self.category = chosenCategory
			self.cancelled = cancelled
			self:setValue(chosenModel)
			if isElement(self.GUI.launchBrowserButton) then
				triggerEvent( "onClientControlBrowserClose", self.GUI.launchBrowserButton )
			end
		end
		self.cancelled = nil
		if startBrowser(self.IDType, callback, self.category, tonumber(self:getValue()), autoSet) then
			triggerEvent("onClientControlBrowserLaunch", self.GUI.launchBrowserButton)
		end
	end,
	focus = function(self)
		self:launchCatalogBrowser(true)
	end
})

editingControl.shortcut("objectID", editingControl.catalogID)
editingControl.shortcut("vehicleID", editingControl.catalogID)
editingControl.shortcut("skinID", editingControl.catalogID)
