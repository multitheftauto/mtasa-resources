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
		self.min = info.min
		self.max = info.max
		self.range = info.max - info.min

		if info.ticks then
			self.tickwidth = 100 / info.ticks
		end

		self.GUI.bar = guiCreateProgressBar ( info.x, info.y, info.width, info.height, info.relative, info.parent )

		local function label(value, right)
			local widget = guiCreateLabel(0, 0, 0, 0, tostring(value), false, self.GUI.bar)
			guiSetFont(widget, "default-bold-small")
			local width, height = guiLabelGetTextExtent(widget), guiLabelGetFontHeight(widget)
			local x = right and guiGetSize(self.GUI.bar, false) - width - 10 or 10
			guiSetPosition(widget, x, height / 2, false)
			guiSetSize(widget, width, height, false)
			guiLabelSetColor(widget, 0, 0, 0)
			return widget
		end
		self.GUI.minLabel = label(self.min)
		self.GUI.maxLabel = label(self.max, true)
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

		local cursor = getCursorPosition()
		if not cursor then return end
		local center = self:screenPosition(self.GUI.bar)
		local width = guiGetSize(self.GUI.bar, false)
		local percent = 50 + 100 * (cursor * GUIState.screenX - center) / width
		percent = math.min(math.max(percent, 0),100) --clamp value

		if self.tickwidth then
			local nearesttick = math.floor( percent / self.tickwidth + .5 )
			percent = nearesttick * self.tickwidth
		end
		self:setValue( ( self.range * percent / 100 ) + self.min )
	end,
	dragHandler = function ( self, button, state, absoluteX, absoluteY )
		if state == "down" then
			if self.drag or not isCursorShowing() then return end
			self.drag = self:addHandler( "onClientMouseMove", self.GUI.bar, self.sliderClicked, true )
		elseif state == "up" and self.drag then
			self:removeHandler(self.drag)
			self.drag = nil
		end
	end,
	focus = function(self)
		setCursorPosition ( self:screenPosition(self.GUI.bar) )
	end
})
