local function addLabel(bar, value, right)
	local label = guiCreateLabel(0, 0, 0, 0, tostring(value), false, bar)
	guiSetFont(label, "default-bold-small")
	local width, height = guiLabelGetTextExtent(label), guiLabelGetFontHeight(label)
	local x = right and guiGetSize(bar, false) - width - 10 or 10
	guiSetPosition(label, x, height / 2, false)
	guiSetSize(label, width, height, false)
	guiLabelSetColor(label, 0, 0, 0)
	return label
end

local function updateFromCursor(self)
	local cursor = getCursorPosition()
	if not cursor then return end
	local center = self:screenPosition(self.GUI.bar)
	local width = guiGetSize(self.GUI.bar, false)
	if width <= 0 then return end
	local fraction = 0.5 + (cursor * GUIState.screenX - center) / width
	if self.ticks then fraction = math.floor(fraction * self.ticks + 0.5) / self.ticks end
	self:setValue(self.min + fraction * self.range)
end

local function stopDrag(self)
	if not self.drag then return end
	self:removeHandler(self.drag)
	self.drag = nil
end

local function drag(self, button, state)
	if button ~= "left" then return end
	if state == "down" and not self.drag and isCursorShowing() then
		self.drag = self:addHandler("onClientMouseMove", self.GUI.bar, updateFromCursor, true)
	elseif state == "up" then
		stopDrag(self)
	end
end

editingControl.register("slider", {
	default = {
		x = 0, y = 0, width = 200, height = 23, relative = false,
		value = 0, min = 0, max = 100,
	},
	constructor = function(self, info)
		self.min, self.max, self.ticks = info.min, info.max, info.ticks
		self.range = self.max - self.min
		local bar = guiCreateProgressBar(info.x, info.y, info.width, info.height, info.relative, info.parent)
		self.GUI.bar = bar
		self:setValue(info.value)
		-- Propagated clicks on a parent tab would reach every slider on it.
		for _, target in ipairs({bar, addLabel(bar, self.min), addLabel(bar, self.max, true)}) do
			self:addHandler("onClientGUIClick", target, updateFromCursor)
			self:addHandler("onClientGUIMouseDown", target, drag)
		end
		self:addHandler("onClientMTAFocusChange", root, stopDrag)
		return self
	end,
	setValue = function(self, value)
		self.value = math.min(math.max(value, self.min), self.max)
		local percent = self.range == 0 and 0 or 100 * (self.value - self.min) / self.range
		guiProgressBarSetProgress(self.GUI.bar, percent)
		self:callChangeHandlers()
		return true
	end,
	getValue = function(self)
		return self.value
	end,
	focus = function(self)
		setCursorPosition(self:screenPosition(self.GUI.bar))
	end,
})
