editingControl.register("number", {
	default = {
		x = 0,
		y = 0,
		width = 200,
		height = 23,
		relative = false,
		value = "",
		maxLength = 10,
		enabled = true,
	},
	constructor = function( self, info )
		self.GUI.editField = guiCreateEdit( info.x, info.y, info.width, info.height, tostring(info.value), info.relative, info.parent )
		if info.maxLength then
			guiEditSetMaxLength( self.GUI.editField, info.maxLength )
		end

		self.min = info.min
		self.max = info.max
		self.enabled = info.enabled
		if self.enabled == nil then self.enabled = true end
		if not self.enabled then
			self:disable()
		end

		self:addHandler( "onClientGUIChanged", self.GUI.editField, self.forceNumber )
		self:addHandler( "onClientGUIChanged", self.GUI.editField, self.forceRange )
		self:setChangeHandler( "onClientGUIChanged", self.GUI.editField, self.callChangeHandlers )

		return self
	end,
	setValue = function( self, value )
		return guiSetText( self.GUI.editField, tostring(value) )
	end,
	getValue = function( self )
		self:forceRange()
		return tonumber(guiGetText( self.GUI.editField ))
	end,
	forceNumber = function( self )
		local inputText = guiGetText( self.GUI.editField )
		local changedText
		if not tonumber( inputText ) then
			local sign = ""
			if inputText:sub(1,1) == '-' then
				sign = '-'
			end

			changedText = string.gsub( inputText, "[^%.%d]", "" )

			local numberParts = split( changedText, string.byte('.') )
			if #numberParts > 0 then
				if #numberParts > 1 then
					--local decimalPart = string.gsub( table.concat(numberParts,'',2), "%.", "" )
					local decimalPart = table.concat(numberParts,'',2)
					if decimalPart == "" then
						changedText = numberParts[1]
					else
						changedText = numberParts[1] .. '.' .. decimalPart
					end
				else
					changedText = numberParts[1]
				end
			end

			changedText = sign .. changedText
		end

		if changedText and changedText ~= inputText then
			guiSetText(self.GUI.editField, changedText)
		end
	end,
	forceRange = function( self )
		local inputNumber = tonumber(guiGetText( self.GUI.editField ))
		if inputNumber then
			local clampedNumber = inputNumber
			if self.min then
				clampedNumber = math.max(clampedNumber, self.min)
			end
			if self.max then
				clampedNumber = math.min(clampedNumber, self.max)
			end
			if clampedNumber ~= inputNumber then
				guiSetText(self.GUI.editField, tostring(clampedNumber))
			end
		end
	end,
	enable = function ( self )
		self.enabled = true
		guiSetEnabled ( self.GUI.editField, true )
		return true
	end,
	disable = function ( self )
		self.enabled = false
		guiSetEnabled ( self.GUI.editField, false )
		return true
	end,
	isEnabled = function ( self )
		return self.enabled
	end,
	focus = function(self)
		setCursorPosition ( self:screenPosition(self.GUI.editField) )
	end,
})

editingControl.register("integer", {
	default = editingControl.number.default,
	constructor = function( self, info )
		editingControl.number.constructor( self, info )

		self:addHandler( "onClientGUIChanged", self.GUI.editField, self.forceInteger )
		self:setChangeHandler( "onClientGUIChanged", self.GUI.editField, self.callChangeHandlers )

		return self
	end,
	setValue = editingControl.number.setValue,
	getValue = editingControl.number.getValue,
	focus = editingControl.number.focus,
	forceNumber = editingControl.number.forceNumber,
	forceRange = editingControl.number.forceRange,
	forceInteger = function( self )
		local inputText = guiGetText( source )
		if tonumber( inputText ) then
			local integerText = string.gsub( inputText, "%.", "" )

			if inputText ~= integerText then
				guiSetText( source, integerText )
			end
		end
	end,
})

editingControl.register("natural", {
	default = editingControl.integer.default,
	constructor = function( self, info )
		editingControl.integer.constructor( self, info )

		self:addHandler( "onClientGUIChanged", self.GUI.editField, self.forceNatural )
		self:setChangeHandler( "onClientGUIChanged", self.GUI.editField, self.callChangeHandlers )

		return self
	end,
	setValue = editingControl.number.setValue,
	getValue = editingControl.number.getValue,
	enable = editingControl.number.enable,
	disable = editingControl.number.disable,
	isEnabled = editingControl.number.isEnabled,
	focus = editingControl.number.focus,
	forceNumber = editingControl.number.forceNumber,
	forceInteger = editingControl.integer.forceInteger,
	forceRange = editingControl.number.forceRange,
	forceNatural = function( self )
		local inputText = guiGetText( source )
		if tonumber( inputText ) then
			if inputText:sub(1,1) == '-' then
				guiSetText( source, inputText:sub(2) )
			end
		end
	end,
})
