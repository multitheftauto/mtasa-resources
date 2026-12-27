local color = editingControl.color
local colorHistory = {}
for i = 1, 9 do
	colorHistory[i] = {255, 255, 255, 200}
end

function color:selectionManualInputRGB()
	if not self.avoidRecursion then
		self.avoidRecursion = true
		local r, g, b, a = self.children.R:getValue(),
		                   self.children.G:getValue(),
				   self.children.B:getValue(),
				   self.children.A:getValue()
		if not r or not g or not b or not a then
			self.avoidRecursion = false
			return
		end
		self.h, self.s, self.l = self:rgb2hsl(r / 255, g / 255, b / 255)
		self:setValue({r, g, b, a})
		self.avoidRecursion = false
	end
end

function color:selectionManualInputHSL()
	if not self.avoidRecursion then
		self.avoidRecursion = true
		local h, s, l = self.children.H:getValue(),
		                self.children.S:getValue(),
				self.children.L:getValue()
		if not h or not s or not l then
			self.avoidRecursion = false
			return
		end
		self.h, self.s, self.l = h / 255, s / 255, l / 256
		local r, g, b = self:hsl2rgb(self.h, self.s, self.l)
		self:setValue({r * 255, g * 255, b * 255, self.value[4]})
		self.avoidRecursion = false
	end
end

function color:updateSelectionWindowEdits()
	self.children.R:setValue(self.value[1])
	self.children.G:setValue(self.value[2])
	self.children.B:setValue(self.value[3])
	self.children.A:setValue(self.value[4])
	self.children.H:setValue(math.floor(self.h * 255))
	self.children.S:setValue(math.floor(self.s * 255))
	self.children.L:setValue(math.floor(self.l * 256))
end

function color:updateTest()
	local r, g, b, a = self.value[1], self.value[2], self.value[3], self.value[4]
	a = a / 255

	for k, label in ipairs(self.GUI.test) do
		guiLabelSetColor(label, r, g, b)
		guiSetAlpha(label, a)
	end
end

function color:openSelect()
	if self.isSelectOpen then return end

	guiSetVisible(self.WGUI.selectWindow, true)
	guiBringToFront(self.WGUI.selectWindow)
	self:addHandler("onClientRender", root, self.updateSelectedValue)
	self:addHandler("onClientClick", root, self.pickColor)

	self.isSelectOpen = true
	self.pickingColor = false
	self.pickingLuminance = false
	self.pickingAlpha = false
	self.h, self.s, self.l = self:rgb2hsl(self.value[1] / 255, self.value[2] / 255, self.value[3] / 255)
end

function color:closeSelect()
	if not self.isSelectOpen then return end

	guiSetVisible(self.WGUI.selectWindow, false)
	self:removeHandler()
	self:removeHandler()

	self.isSelectOpen = false

	self:addCurrentColorToHistory()
end

function color:addCurrentColorToHistory()
	-- First look up in color history to check if the
	-- current color is already present there
	for i=1,9 do
		local color = colorHistory[i]
		if color[1] == self.value[1] and
		   color[2] == self.value[2] and
		   color[3] == self.value[3] and
		   color[4] == self.value[4]
		then
			return
		end
	end

	-- Pop the last color and insert the new value
	table.remove(colorHistory)
	table.insert(colorHistory, 1, {unpack(self.value)})
end

function color:updateSelectedValue()
	if not guiGetVisible(self.WGUI.selectWindow) then return end

	local r, g, b

	-- Check for color changes
	local wx, wy = guiGetPosition(self.WGUI.selectWindow, false)
	local paletteX, paletteY = wx + self.selectWindow.paletteX, wy + self.selectWindow.paletteY
	local luminanceX, luminanceY = paletteX + 255 + self.selectWindow.luminanceOffset, paletteY
	local alphaX, alphaY = paletteX + 255 + self.selectWindow.alphaOffset - 1, paletteY
	local cursorX, cursorY = getCursorPosition()
	local screenW, screenH = guiGetScreenSize()

	cursorX = cursorX * screenW
	cursorY = cursorY * screenH

	if self.pickingColor then
		if cursorX < paletteX then cursorX = paletteX
		elseif cursorX > paletteX + 255 then cursorX = paletteX + 255 end
		if cursorY < paletteY then cursorY = paletteY
		elseif cursorY > paletteY + 255 then cursorY = paletteY + 255 end

		setCursorPosition(cursorX, cursorY)

		self.h, self.s  = (cursorX - paletteX) / 255, (255 - cursorY + paletteY) / 255
		r, g, b = self:hsl2rgb(self.h, self.s, self.l)
		self.avoidRecursion = true
		self:setValue({r*255, g*255, b*255, self.value[4]})
		self.avoidRecursion = false
	elseif self.pickingLuminance then
		if cursorY < luminanceY then cursorY = luminanceY
		elseif cursorY > luminanceY + 256 then cursorY = luminanceY + 256 end

		setCursorPosition(cursorX, cursorY)

		self.l = (256 - cursorY + luminanceY) / 256
		r, g, b = self:hsl2rgb(self.h, self.s, self.l)
		self.avoidRecursion = true
		self:setValue({r*255, g*255, b*255, self.value[4]})
		self.avoidRecursion = false
	elseif self.pickingAlpha then
		if cursorY < alphaY then cursorY = alphaY
		elseif cursorY > alphaY + 255 then cursorY = alphaY + 255 end

		setCursorPosition(cursorX, cursorY)

		self.avoidRecursion = true
		self:setValue({self.value[1], self.value[2], self.value[3], cursorY - alphaY})
		self.avoidRecursion = false
	end

	-- Draw the lines pointing to the current selected color
	local x = paletteX + (self.h * 255)
	local y = paletteY + ((1 - self.s) * 255)
	local color = tocolor(0, 0, 0, 255)

	dxDrawLine(x - 12, y, x - 2, y, color, 3, true)
	dxDrawLine(x + 2, y, x + 12, y, color, 3, true)
	dxDrawLine(x, y - 12, x, y - 2, color, 3, true)
	dxDrawLine(x, y + 2, x, y + 12, color, 3, true)

	-- Draw the luminance for this color
	for i3=0,256 do
		local _r, _g, _b = self:hsl2rgb(self.h, self.s, (256 - i3) / 256)
		local color2 = tocolor(_r * 255, _g * 255, _b * 255, 255)
		dxDrawRectangle(luminanceX, luminanceY + i3, self.selectWindow.luminanceWidth, 1, color2, true)
	end

	-- Draw the luminance position marker
	local arrowX = luminanceX + self.selectWindow.luminanceWidth + 4
	local arrowY = luminanceY + ((1 - self.l) * 256)
	dxDrawLine(arrowX, arrowY, arrowX + 8, arrowY, tocolor(255, 255, 255, 255), 2, true)

	-- Draw the alpha for this color
	for i2=0,255 do
		local color2 = tocolor(self.value[1], self.value[2], self.value[3], i2)
		dxDrawRectangle(alphaX, alphaY + i2, self.selectWindow.alphaWidth + 1, 1, color2, true)
	end

	-- Draw the alpha position marker
	arrowX = alphaX + self.selectWindow.alphaWidth + 4
	arrowY = alphaY + self.value[4]
	dxDrawLine(arrowX, arrowY, arrowX + 8, arrowY, tocolor(255, 255, 255, 255), 2, true)

	-- Draw the recently used colors
	local boxWidth = (self.selectWindow.historyWidth - 15) / 3
	local boxHeight = (self.selectWindow.historyHeight - 45) / 3
	for i2=1,3 do
		for j=1,3 do
			local color2 = colorHistory[j + ((i2 - 1) * 3)]
			local x2 = wx + self.selectWindow.historyX + ((boxWidth + 5) * (j-1))
			local y2 = wy + self.selectWindow.historyY + 30 + ((boxHeight + 5) * (i2-1))
			dxDrawRectangle(x2, y2, boxWidth, boxHeight, tocolor(unpack(color2)), true)
		end
	end
end

function color:isCursorInArea(cursorX, cursorY, minX, minY, maxX, maxY)
	if cursorX < minX or cursorX > maxX or
	   cursorY < minY or cursorY > maxY
	then
		return false
	end
	return true
end

function color:pickColor(button, state, cursorX, cursorY)
	if button ~= "left" then return end

	local wx, wy = guiGetPosition(self.WGUI.selectWindow, false)
	local ww, wh = guiGetSize(self.WGUI.selectWindow, false)

	local isOutsideWindow = not self:isCursorInArea(cursorX, cursorY, wx, wy, wx+ww, wy+wh)

	local minX, minY, maxX, maxY = wx + self.selectWindow.paletteX,
	                               wy + self.selectWindow.paletteY,
				       wx + self.selectWindow.paletteX + 255,
				       wy + self.selectWindow.paletteY + 255
	local isInPalette = self:isCursorInArea(cursorX, cursorY, minX, minY, maxX, maxY)

	minX, maxX = maxX + self.selectWindow.luminanceOffset,
	             maxX + self.selectWindow.luminanceOffset + self.selectWindow.luminanceWidth + 12
	maxY = maxY + 1
	local isInLuminance = self:isCursorInArea(cursorX, cursorY, minX, minY, maxX, maxY)
	maxY = maxY - 1

	minX, maxX = wx + self.selectWindow.paletteX + 255 + self.selectWindow.alphaOffset,
	             wx + self.selectWindow.paletteX + 255 + self.selectWindow.alphaOffset + self.selectWindow.alphaWidth + 12
	local isInAlpha = self:isCursorInArea(cursorX, cursorY, minX, minY, maxX, maxY)

	minX, minY, maxX, maxY = wx + self.selectWindow.historyX,
	                         wy + self.selectWindow.historyY,
				 wx + self.selectWindow.historyX + self.selectWindow.historyWidth,
				 wy + self.selectWindow.historyY + self.selectWindow.historyHeight
	local isInHistory = self:isCursorInArea(cursorX, cursorY, minX, minY, maxX, maxY)

	if state == "down" then
		if isOutsideWindow then
			self:closeSelect()
		elseif isInPalette then
			self.pickingColor = true
		elseif isInLuminance then
			self.pickingLuminance = true
		elseif isInAlpha then
			self.pickingAlpha = true
		elseif isInHistory then
			self:pickHistory(cursorX - minX, cursorY - minY)
		end
	elseif state == "up" then
		if self.pickingColor then
			self.pickingColor = false
		elseif self.pickingLuminance then
			self.pickingLuminance = false
		elseif self.pickingAlpha then
			self.pickingAlpha = false
		end
	end
end

function color:pickHistory(cursorX, cursorY)
	local relX = cursorX
	local relY = cursorY - 25

	if relX < 0 or relY < 0 then return end

	local boxWidth = (self.selectWindow.historyWidth - 15) / 3
	local boxHeight = (self.selectWindow.historyHeight - 45) / 3

	local modX = relX % (boxWidth + 5)
	local modY = relY % (boxHeight + 5)

	if modX > boxWidth or modY > boxHeight then return end

	local j = math.floor(relX / (boxWidth + 5))
	local i = math.floor(relY / (boxHeight + 5))
	local box = j + 1 + i * 3

	if box < 1 or box > #colorHistory then return end
	local color = colorHistory[box]
	self.h, self.s, self.l = self:rgb2hsl(color[1] / 255, color[2] / 255, color[3] / 255)
	self.avoidRecursion = true
	self:setValue(color)
	self.avoidRecursion = false
end
