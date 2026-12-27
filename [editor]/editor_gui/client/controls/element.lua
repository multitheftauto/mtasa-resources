editingControl.register("element", {
	default = {
		x = 0,
		y = 0,
		width = 200,
		height = 23,
		relative = false,
		editWidth = .5,
		clearButtonWidth = .2,
		browseButtonWidth = .3,
		value = nil,
		types = {},
		ignoredElements = {},
	},
	constructor = function( self, info )
		local editWidth = info.width * self.default.editWidth
		local clearButtonWidth = info.width * self.default.clearButtonWidth
		local browseButtonWidth = info.width * self.default.browseButtonWidth

		self.GUI.editField = guiCreateEdit( info.x, info.y, editWidth, info.height, "", info.relative, info.parent )
		self.GUI.clearButton = guiCreateButton( info.x  + editWidth, info.y, clearButtonWidth, info.height, "X", info.relative, info.parent )
		self.GUI.launchBrowserButton = guiCreateButton( info.x  + editWidth + clearButtonWidth, info.y, browseButtonWidth, info.height, "Browse", info.relative, info.parent )

		guiEditSetReadOnly(self.GUI.editField, true)

		self:setIgnoredElements( info.ignoredElements )
		if info.validvalues then
			info.types = info.validvalues
		end
		self:setTypes( info.types )
		self:setValue( info.value )
		self:addHandler( "onClientGUIClick", self.GUI.clearButton, self.clearValue )
		self:addHandler( "onClientGUIClick", self.GUI.launchBrowserButton, self.launchElementBrowser )

		return self
	end,
	setValue = function( self, value )
		if not value then
			value = nil
		elseif type(value) == "string" then
			value = getElementByID( value )
		end

		if isElement(value) then
			local valueType = getElementType(value)

			-- if only certain types are allowed, check our value belongs to one
			if #self.types > 0 then
				local isAllowed = false
				for i, allowedType in ipairs(self.types) do
					if valueType == allowedType then
						isAllowed = true
						break
					end
				end
				if not isAllowed then
					return false
				end
			end

			self.value = value
			guiSetText( self.GUI.editField, valueType..":"..(getElementID( value ) or "<no id>") )
			self:callChangeHandlers()
			return true
		elseif value == nil then
			self.value = nil
			guiSetText( self.GUI.editField, "<none>" )
			self:callChangeHandlers()
			return true
		else
			return false
		end
	end,
	getValue = function( self )
		return self.value
	end,
	clearValue = function( self )
		return self:setValue(nil)
	end,
	setTypes = function( self, types )
		local typesArgType = type(types)
		if typesArgType == "table" then
			self.types = types
			return true
		elseif typesArgType == "string" then
			self.types = {types}
			return true
		else
			return false
		end
	end,
	setIgnoredElements = function( self, ignoredElements )
		self.ignoredElements = ignoredElements
	end,
	launchElementBrowser = function( self )
		local previousCamera = {getCameraMatrix()}
		local callback = function( elementID )
			setCameraMatrix(unpack(previousCamera))
			triggerEvent( "onClientControlBrowserClose", self.GUI.launchBrowserButton )
			return self:setValue( elementID )
		end
		if #self.types > 0 then
			showCurrentBrowser ( self.types, self.ignoredElements, false, false, callback )
		else
			showCurrentBrowser ( false, self.ignoredElements, false, false, callback )
		end
		triggerEvent( "onClientControlBrowserLaunch", self.GUI.launchBrowserButton )
	end,
	focus = function(self)
		self:launchBrowserButton()
	end,
})
