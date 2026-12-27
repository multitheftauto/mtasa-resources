editingControl.register("color", {
	default = {
		x = 0,
		y = 0,
		width = 200,
		height = 20,
		buttonWidth = .38,
		testWidth = .6,
		testHeight = 1,
		relative = false,
		value = "#ff0000ff",
		selectWindow =
		{
			width = 350,
			height = 400,
			paletteX = 18,
			paletteY = 30,
			luminanceOffset = 10,
			luminanceWidth = 15,
			alphaOffset = 25 + 17,
			alphaWidth = 15,
			rgbX = 265,
			rgbY = 300,
			rgbWidth = 50,
			rgbHeight = 21,
			hslX = 190,
			hslY = 300,
			hslWidth = 50,
			hslHeight = 21,
			historyX = 18,
			historyY = 300,
			historyWidth = 140,
			historyHeight = 80,
		}
	},
	constructor = function( self, info )
		self.value = self:convertColorToTable(info.value)

		self.testWidth = info.width * self.default.testWidth
		self.testHeight = info.height * self.default.testHeight
		self.buttonWidth = info.width * self.default.buttonWidth

		local height = 10
		local sizeX, sizeY = guiGetSize(info.parent, false)
		if not sizeX then
			sizeX, sizeY = guiGetScreenSize()
		end
		if info.relative then
			height = height / sizeY
		end
		local fillerString = string.rep('l', math.ceil(sizeX/2))

		self.GUI.test = { }
		local numlabels = math.ceil(self.testHeight / height) - 1

		for i6=0,numlabels do
			if i6 == numlabels then
				height = self.testHeight - ((i6-1)*height)
			end
			self.GUI.test[(i6*2) + 1] = guiCreateLabel(info.x, info.y + 7*i6, self.testWidth, height, fillerString, info.relative, info.parent)
			self.GUI.test[(i6*2) + 2] = guiCreateLabel(info.x+1, info.y + 7*i6, self.testWidth, height, fillerString, info.relative, info.parent)
		end

		self.GUI.changeButton = guiCreateButton(info.x + self.testWidth + sizeX * 0.02, info.y,
		                                        self.buttonWidth, info.height,
							"Change", info.relative, info.parent)

		-- Create the color selection window
		local screenW, screenH = guiGetScreenSize()
		self.selectWindow = info.selectWindow
		self.WGUI.selectWindow = guiCreateWindow(screenW - info.selectWindow.width, (screenH - info.selectWindow.height) / 2,
		                                        info.selectWindow.width, info.selectWindow.height, "Pick a color", false)
		guiSetVisible(self.WGUI.selectWindow, false)
		guiWindowSetSizable(self.WGUI.selectWindow, false)

		self.WGUI.palette = guiCreateStaticImage(self.selectWindow.paletteX, self.selectWindow.paletteY,
		                                        256, 256, "client/images/palette.png", false, self.WGUI.selectWindow)
		self.WGUI.alphaBar = guiCreateStaticImage(self.selectWindow.paletteX + 255 + self.selectWindow.alphaOffset, self.selectWindow.paletteY,
		                                         self.selectWindow.alphaWidth, 255, "client/images/alpha.png", false, self.WGUI.selectWindow)
		self:updateTest()

		self:addHandler("onClientGUIClick", self.GUI.changeButton, self.openSelect, false)
		self.isSelectOpen = false

		local window = info.selectWindow
		local defaults = {__index = info}
		local function addChannel(key, value, row, isHSL)
			local x = isHSL and window.hslX or window.rgbX
			local height = isHSL and window.hslHeight or window.rgbHeight
			local y = (isHSL and window.hslY or window.rgbY) + row * height
			local input = editingControl.natural:create(setmetatable({
				x = x + 10, y = y, width = isHSL and window.hslWidth or window.rgbWidth,
				height = height, value = value, min = 0, max = key == "L" and 256 or 255,
				parent = self.WGUI.selectWindow,
			}, defaults))
			self.children[key] = input
			local update = isHSL and self.selectionManualInputHSL or self.selectionManualInputRGB
			input:addChangeHandler(function() update(self) end)

			local alpha = key == "A"
			local label = guiCreateLabel(alpha and x - 25 or x, y + 3, alpha and 50 or 10, 20,
				alpha and "Alpha" or key, false, self.WGUI.selectWindow)
			self.WGUI["label" .. key] = label
			guiSetFont(label, "default-bold-small")
		end

		for i, key in ipairs({"R", "G", "B", "A"}) do
			addChannel(key, self.value[i], i - 1, false)
		end
		self.h, self.s, self.l = self:rgb2hsl(self.value[1] / 255, self.value[2] / 255, self.value[3] / 255)
		addChannel("H", math.floor(self.h * 255), 0, true)
		addChannel("S", math.floor(self.s * 255), 1, true)
		addChannel("L", math.floor(self.l * 256), 2, true)

		self.WGUI.historyLabel = guiCreateLabel(info.selectWindow.historyX, info.selectWindow.historyY,
		                                       150, 15, "Recently used colors:", false, self.WGUI.selectWindow)

		self.avoidRecursion = false

		return self
	end,
	setValue = function( self, value )
		self.value = self:convertColorToTable(value)

		self:updateTest()
		local avoidRecursion = self.avoidRecursion
		self.avoidRecursion = true
		self:updateSelectionWindowEdits()
		self.avoidRecursion = avoidRecursion
		self:callChangeHandlers()

		return true
	end,
	getValue = function( self )
		local colorStr = "#" .. string.format("%02X%02X%02X%02X", self.value[1], self.value[2], self.value[3], self.value[4])
		return colorStr
	end,
	focus = function(self)
		setCursorPosition ( self:screenPosition(self.WGUI.selectWindow) )
		self:openSelect()
	end,
})
editingControl.colour = editingControl.color
