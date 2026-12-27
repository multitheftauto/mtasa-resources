editingControl.register("blipID", {
	default = {
		x = 0,
		y = 0,
		width = 200,
		height = 20,
		iconY = 2,
		iconWidth = 16,
		iconHeight = 16,
		iconPadding = 7,
		idWidth = 60,
		browserWidth = 260,
		browserHeight = 270,
		relative = false,
	},
	constructor = function( self, info )
		self.value = info.value
		self.parent = info.parent

		self.GUI.icon = guiCreateStaticImage(info.x, info.y + info.iconY,
		                                     info.iconWidth, info.iconHeight,
						     "client/images/blips/" .. tostring(self.value) .. ".png",
						     info.relative, info.parent)

		local info_mt = {__index=info}
		local infoID = setmetatable( {value=info.value, width=info.idWidth,
		                              x=info.x + info.iconWidth + info.iconPadding,
					      min=0, max=63}, info_mt )

		self.children.ID = editingControl.natural:create(infoID)
		self.children.ID:addChangeHandler(function() self:setValue(self.children.ID:getValue()) end)

		local changeX = info.x + info.iconWidth + info.idWidth + info.iconPadding
		local changeWidth = info.width - info.iconWidth - info.idWidth - info.iconPadding
		self.GUI.change = guiCreateButton(changeX, info.y,
		                                  changeWidth, info.height,
						  "Change", info.relative, info.parent)
		self:addHandler("onClientGUIClick", self.GUI.change, self.openBrowser, false)

		local screenWidth, screenHeight
		if info.relative then
			screenWidth, screenHeight = 1,1
		else
			screenWidth, screenHeight = guiGetScreenSize()
		end
		local browserX = screenWidth - info.browserWidth
		local browserY = (screenHeight - info.browserHeight) / 2

		self.WGUI.browser = guiCreateWindow(browserX, browserY,
		                                   info.browserWidth, info.browserHeight,
						   "Choose an icon", info.relative)
		guiSetVisible(self.WGUI.browser, false)
		self.browserActive = false

		self.WGUI.browserIcons = {}
		for i=0,7 do
			for j=0,7 do
				local iconX = 12 + (j*30)
				local iconY = 25 + (i*30)
				local id = i*8+j
				self.WGUI.browserIcons[id] = guiCreateStaticImage(iconX, iconY, 24, 24,
				                                                 "client/images/blips/"..id..".png",
										 false, self.WGUI.browser)
			end
		end

		return self
	end,
	setValue = function( self, value )
		if value and not self.avoidRecursion then
			self.avoidRecursion = true
			self.children.ID:setValue(value)
			self.avoidRecursion = false

			self.value = value
			guiStaticImageLoadImage(self.GUI.icon, "client/images/blips/" .. tostring(self.value) .. ".png")

			self:callChangeHandlers()
		end
	end,
	getValue = function( self )
		return self.value
	end,
	openBrowser = function( self )
		if not self.browserActive then
			guiSetVisible(self.WGUI.browser, true)
			self:addHandler("onClientGUIClick", self.WGUI.browser, self.browserClick, true)
			self.browserActive = true
		end
	end,
	closeBrowser = function( self )
		if self.browserActive then
			guiSetVisible(self.WGUI.browser, false)
			self:removeHandler()
			self.browserActive = false
		end
	end,
	browserClick = function( self, button, buttonState )
		if button ~= "left" then return end

		for id=0, 63 do
			if self.WGUI.browserIcons[id] == source then
				self:closeBrowser()
				self:setValue(id)
				break
			end
		end
	end,
	focus = function(self)
		setCursorPosition ( self:screenPosition(self.WGUI.browser) )
		self:openBrowser()
	end,
})
