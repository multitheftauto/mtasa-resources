local guiRoot = getResourceGUIElement(getThisResource())

editingControl.register("slider", {
	default = {
		x = 0,
		y = 0,
		width = 200,
		height = 23,
		relative = false,
		value = 0,
		min = 0,
		max = 100,
	},
	constructor = function ( self, info )
		self.relative = info.relative

		self.min = info.min
		self.max = info.max
		self.range = info.max - info.min

		if info.ticks then
			self.tickwidth = 100 / info.ticks
		end

		self.GUI.bar = guiCreateProgressBar ( info.x, info.y, info.width, info.height, info.relative, info.parent )

		local absoluteBarWidth = (guiGetSize(self.GUI.bar, false))
		local padLeft  = 10 --px
		local padRight = 10 --px

		self.GUI.minLabel = guiCreateLabel ( 0, 0, 0, 0, tostring(self.min), false, self.GUI.bar )
		local minHeight = guiLabelGetFontHeight(self.GUI.minLabel)
		local minExtent = guiLabelGetTextExtent(self.GUI.minLabel)
		guiSetPosition(self.GUI.minLabel, padLeft, minHeight/2, false)
		guiSetSize(self.GUI.minLabel, minExtent, minHeight, false)
		guiSetFont(self.GUI.minLabel, "default-bold-small")
		guiLabelSetColor(self.GUI.minLabel, 0, 0, 0)

		self.GUI.maxLabel = guiCreateLabel ( 0, 0, 0, 0, tostring(self.max), false, self.GUI.bar )
		local maxHeight = guiLabelGetFontHeight(self.GUI.maxLabel)
		local maxExtent = guiLabelGetTextExtent(self.GUI.maxLabel)
		guiSetPosition(self.GUI.maxLabel, absoluteBarWidth - maxExtent - padRight, maxHeight/2, false)
		guiSetSize(self.GUI.maxLabel, maxExtent, maxHeight, false)
		guiSetFont(self.GUI.maxLabel, "default-bold-small")
		guiLabelSetColor(self.GUI.maxLabel, 0, 0, 0)

		-- It's safe to call setValue in the constructor, since there shouldn't be
		-- any change handlers registered at this moment. -- ryden
		self:setValue(info.value)

		self:addHandler( "onClientGUIClick", self.GUI.bar, self.sliderClicked, true )
		self:addHandler( "onClientGUIMouseDown", self.GUI.bar, self.dragHandler, true )

		return self
	end,
	setValue = function( self, value )
		value = math.min(math.max(value, self.min), self.max)
		local percent = 100 * (value - self.min) / self.range
		guiProgressBarSetProgress ( self.GUI.bar, percent )
		self.percent = percent

		self:callChangeHandlers()

		return true
	end,
	getValue = function( self )
		return ( self.range * self.percent / 100 ) + self.min
	end,
	sliderClicked = function ( self )
		if source ~= self.GUI.bar and source ~= self.GUI.minLabel and source ~= self.GUI.maxLabel then
			return
		end

		local clickedX
		if self.relative then
			clickedX = getCursorPosition() * (guiGetScreenSize())
		else
			clickedX = getCursorPosition()
		end

		local currentStartX = guiGetPosition( self.GUI.bar, false )
		local currentWidth = guiGetSize( self.GUI.bar, false )

		local guiParent = getElementParent( self.GUI.bar )
		while guiParent ~= guiRoot do
			currentStartX = currentStartX + guiGetPosition(guiParent, false)
			guiParent = getElementParent( guiParent )
		end

		local percent = 100 * ( clickedX - currentStartX ) / currentWidth
		percent = math.min(math.max(percent, 0),100) --clamp value

		if self.tickwidth then
			local nearesttick = math.floor( percent / self.tickwidth + .5 )
			percent = nearesttick * self.tickwidth
		end
		self:setValue( ( self.range * percent / 100 ) + self.min )
	end,
	dragHandler = function ( self, button, state, absoluteX, absoluteY )
		if state == "down" then
			if not isCursorShowing() then return end
			self:addHandler( "onClientMouseMove", self.GUI.bar, self.sliderClicked, true )
		elseif state == "up" then
			self:removeHandler(3)
		end
	end,
	focus = function(self)
		setCursorPosition ( self:screenPosition(self.GUI.bar) )
	end
})
