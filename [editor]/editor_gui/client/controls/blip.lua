local blip = {
	default = {
		x = 0, y = 0, width = 200, height = 20, relative = false, value = 0,
		iconY = 2, iconWidth = 16, iconHeight = 16, iconPadding = 7, idWidth = 60,
		browserWidth = 260, browserHeight = 270,
	},
}
editingControl.register("blipID", blip)

local function iconPath(id)
	return "client/images/blips/" .. id .. ".png"
end

local function iconID(value)
	local id = tonumber(value)
	if id then return math.max(0, math.min(63, math.floor(id))) end
end

function blip:constructor(info)
	self.value = iconID(info.value) or 0
	self.browserWidth, self.browserHeight = info.browserWidth, info.browserHeight
	self.GUI.icon = guiCreateStaticImage(info.x, info.y + info.iconY, info.iconWidth, info.iconHeight,
		iconPath(self.value), info.relative, info.parent)

	local offset = info.iconWidth + info.iconPadding
	self.children.ID = editingControl.natural:create{
		x = info.x + offset, y = info.y, width = info.idWidth, height = info.height,
		relative = info.relative, parent = info.parent, value = self.value, min = 0, max = 63,
	}
	self.children.ID:addChangeHandler(function(field)
		local id = field:getValue()
		if id and id ~= self.value then self:setValue(id) end
	end)

	offset = offset + info.idWidth
	self.GUI.change = guiCreateButton(info.x + offset, info.y, info.width - offset, info.height,
		"Change", info.relative, info.parent)
	self:addHandler("onClientGUIClick", self.GUI.change, self.openBrowser)
	return self
end

function blip:setValue(value)
	local id = iconID(value)
	if not id then return false end
	self.value = id
	if self.children.ID:getValue() ~= id then self.children.ID:setValue(id) end
	guiStaticImageLoadImage(self.GUI.icon, iconPath(id))
	self:callChangeHandlers()
	return true
end

function blip:getValue()
	return self.value
end

function blip:openBrowser()
	if self.WGUI.browser then return guiSetVisible(self.WGUI.browser, true) end
	local width, height = self.browserWidth, self.browserHeight
	local window = guiCreateWindow(GUIState.screenX - width, (GUIState.screenY - height) / 2,
		width, height, "Choose an icon", false)
	self.WGUI.browser = window
	local icons = {}
	for id = 0, 63 do
		local x, y = 12 + id % 8 * 30, 25 + math.floor(id / 8) * 30
		local icon = guiCreateStaticImage(x, y, 24, 24, iconPath(id), false, window)
		icons[icon] = id
	end
	self:addHandler("onClientGUIClick", window, function(control, button)
		local id = icons[source]
		if button ~= "left" or not id then return end
		guiSetVisible(window, false)
		control:setValue(id)
	end, true)
end

function blip:focus()
	self:openBrowser()
	setCursorPosition(self:screenPosition(self.WGUI.browser))
end
