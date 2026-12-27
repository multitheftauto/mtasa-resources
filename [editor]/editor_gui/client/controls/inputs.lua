editingControl.register("string", {
	default = {
		x = 0,
		y = 0,
		width = 200,
		height = 23,
		relative = false,
		value = "",
	},
	constructor = function( self, info )
		self.GUI.editField = guiCreateEdit( info.x, info.y, info.width, info.height, tostring(info.value or ""), info.relative, info.parent )

		self:addHandler( "onClientGUIChanged", self.GUI.editField, self.callChangeHandlers )

		return self
	end,
	setValue = function( self, value )
		return guiSetText( self.GUI.editField, tostring(value or "") )
	end,
	getValue = function( self )
		return guiGetText( self.GUI.editField )
	end,
	focus = function(self)
		setCursorPosition ( self:screenPosition(self.GUI.editField) )
	end,
})

editingControl.register("plate", {
	default = editingControl.string.default,
	constructor = function( self, info )
		editingControl.string.constructor( self, info )

		self:addHandler( "onClientGUIChanged", self.GUI.editField, self.forcePlate )
		self:setChangeHandler( "onClientGUIChanged", self.GUI.editField, self.callChangeHandlers )

		return self
	end,
	setValue = editingControl.string.setValue,
	getValue = editingControl.string.getValue,
	focus = editingControl.number.focus,
	forcePlate = function( self )
		local inputText = guiGetText( source )
		if inputText ~= "" and string.find( inputText, "[^%d%u ]+" ) then
			guiSetText( source, string.upper(string.gsub( inputText, "[^%d%a ]", "" )) )
		end
	end,
})

editingControl.register("boolean", {
	default = {
		x = 0,
		y = 0,
		width = 200,
		height = 23,
		relative = false,
		label = "",
		value = false,
	},
	constructor = function( self, info )
		self.GUI.checkbox = guiCreateCheckBox ( info.x, info.y, info.width, info.height, info.label, info.value, info.relative, info.parent )
		local changeFunction = function ( control, button, state )
			if state == "up" then self:callChangeHandlers() end
		end
		self:setChangeHandler( "onClientGUIMouseDown", self.GUI.checkbox, changeFunction, false )
		return self
	end,
	setValue = function( self, value )
		local ret = guiCheckBoxSetSelected( self.GUI.checkbox, value )
		self:callChangeHandlers()
		return ret
	end,
	getValue = function( self )
		return guiCheckBoxGetSelected( self.GUI.checkbox )
	end,
	setPosition = function ( self, x, y, relative )
		return guiSetPosition ( self.GUI.checkbox, x, y, relative )
	end,
	focus = function(self)
		setCursorPosition ( self:screenPosition(self.GUI.checkbox) )
	end,
})
