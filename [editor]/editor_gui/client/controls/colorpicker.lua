local color = editingControl.color
local paletteX, paletteY = 18, 30
local lightX, alphaX, barWidth = 265, 296, 15
local channels = {"R", "G", "B", "A", "H", "S", "L"}
local history = {}
local initial = {value = "#FFFFFFC8", tint = tocolor(255, 255, 255, 200)}
for i = 1, 9 do history[i] = initial end

function color:refreshChannels()
	self.updating = true
	local r, g, b, a = unpack(self.value)
	local values = {r, g, b, a, math.floor(self.h * 255), math.floor(self.s * 255), math.floor(self.l * 256)}
	for i, key in ipairs(channels) do
		local input = self.children[key]
		if input:getValue() ~= values[i] then input:setValue(values[i]) end
	end
	self.updating = false
end

local function editChannel(self, key)
	if self.updating then return end
	local fields = self.children
	if key == "A" then
		local alpha = fields.A:getValue()
		if alpha then self:update({self.value[1], self.value[2], self.value[3], alpha}) end
	elseif key == "H" or key == "S" or key == "L" then
		local h, s, l = fields.H:getValue(), fields.S:getValue(), fields.L:getValue()
		if h and s and l then self:setHSL(h / 255, s / 255, l / 256) end
	else
		local r, g, b = fields.R:getValue(), fields.G:getValue(), fields.B:getValue()
		if r and g and b then self:setValue({r, g, b, self.value[4]}) end
	end
end

local function createPicker(self)
	local window = guiCreateWindow(GUIState.screenX - 350, (GUIState.screenY - 400) / 2, 350, 400, "Pick a color", false)
	self.WGUI.selectWindow = window
	guiWindowSetSizable(window, false)
	guiCreateStaticImage(paletteX, paletteY, 256, 256, "client/images/palette.png", false, window)
	guiCreateStaticImage(paletteX + alphaX, paletteY, barWidth + 1, 255, "client/images/alpha.png", false, window)
	guiCreateLabel(18, 300, 150, 15, "Recently used colors:", false, window)
	for i, key in ipairs(channels) do
		local x = i <= 4 and 265 or 190
		local y = 300 + ((i - 1) % 4) * 21
		local alpha = key == "A"
		local label = guiCreateLabel(alpha and x - 25 or x, y + 3, alpha and 50 or 10, 20,
			alpha and "Alpha" or key, false, window)
		guiSetFont(label, "default-bold-small")
		local input = editingControl.natural:create{
			x = x + 10, y = y, width = 50, height = 21, min = 0, max = key == "L" and 256 or 255, parent = window,
		}
		self.children[key] = input
		input:addChangeHandler(function() editChannel(self, key) end)
	end
end

function color:openSelect()
	if self.isSelectOpen then return end
	if not self.WGUI.selectWindow then createPicker(self) end
	self.isSelectOpen = true
	self:refreshChannels()
	guiSetVisible(self.WGUI.selectWindow, true)
	guiBringToFront(self.WGUI.selectWindow)
	self:addHandler("onClientRender", root, self.renderPicker)
	self:addHandler("onClientClick", root, self.pickColor)
end

function color:closeSelect()
	if not self.isSelectOpen then return end
	self.isSelectOpen, self.drag = false, nil
	guiSetVisible(self.WGUI.selectWindow, false)
	self:removeHandler()
	self:removeHandler()
	local value = self:getValue()
	for _, previous in ipairs(history) do
		if value == previous.value then return end
	end
	table.remove(history)
	table.insert(history, 1, {value = value, tint = tocolor(unpack(self.value))})
end

-- All picker coordinates are relative to the top left of the palette.
local function origin(self)
	local x, y = guiGetPosition(self.WGUI.selectWindow, false)
	return x + paletteX, y + paletteY
end

local function swatch(i)
	local width, height = 125 / 3, 35 / 3
	return (i - 1) % 3 * (width + 5), 300 + math.floor((i - 1) / 3) * (height + 5), width, height
end

local function drag(self, x, y)
	local limit = self.drag == "light" and 256 or 255
	local row = math.max(0, math.min(limit, y))
	local column = self.drag == "palette" and math.max(0, math.min(255, x)) or x
	if column ~= x or row ~= y then
		local ox, oy = origin(self)
		setCursorPosition(ox + column, oy + row)
	end
	if self.drag == "palette" then
		local h, s = column / 255, (255 - row) / 255
		if h ~= self.h or s ~= self.s then self:setHSL(h, s, self.l) end
	elseif self.drag == "light" then
		local l = (256 - row) / 256
		if l ~= self.l then self:setHSL(self.h, self.s, l) end
	elseif math.floor(row) ~= self.value[4] then
		self:update({self.value[1], self.value[2], self.value[3], math.floor(row)})
	end
end

function color:pickColor(button, state, x, y)
	if button ~= "left" then return end
	self.drag = nil
	if state ~= "down" or not guiGetVisible(self.WGUI.selectWindow) then return end
	local ox, oy = origin(self)
	x, y = x - ox, y - oy
	local function inside(left, top, width, height)
		return x >= left and x <= left + width and y >= top and y <= top + height
	end
	if not inside(-paletteX, -paletteY, guiGetSize(self.WGUI.selectWindow, false)) then
		self:closeSelect()
	elseif inside(0, 0, 255, 255) then
		self.drag = "palette"
	elseif inside(lightX, 0, barWidth + 12, 256) then
		self.drag = "light"
	elseif inside(alphaX, 0, barWidth + 12, 255) then
		self.drag = "alpha"
	else
		for i, entry in ipairs(history) do
			if inside(swatch(i)) then return self:setValue(entry.value) end
		end
	end
	if self.drag then drag(self, x, y) end
end

local black, white = tocolor(0, 0, 0), tocolor(255, 255, 255)
local function marker(x, y)
	dxDrawLine(x + barWidth + 4, y, x + barWidth + 12, y, white, 2, true)
end

function color:renderPicker()
	if not guiGetVisible(self.WGUI.selectWindow) or not isMTAWindowFocused() then
		self.drag = nil
		return
	end
	if self.drag and not getKeyState("mouse1") then self.drag = nil end
	local x, y = origin(self)
	if self.drag then
		local cx, cy = getCursorPosition()
		if cx then drag(self, cx * GUIState.screenX - x, cy * GUIState.screenY - y) end
	end
	local px, py = x + self.h * 255, y + (1 - self.s) * 255
	for direction = -1, 1, 2 do
		dxDrawLine(px + direction * 2, py, px + direction * 12, py, black, 3, true)
		dxDrawLine(px, py + direction * 2, px, py + direction * 12, black, 3, true)
	end

	-- At fixed hue and saturation, RGB varies linearly on either side of half lightness.
	local r, g, b = self:hsl2rgb(self.h, self.s, 0.5)
	local mid = tocolor(r * 255, g * 255, b * 255)
	local left, right = x + lightX, x + lightX + barWidth
	dxDrawPrimitive("trianglestrip", true, {left, y, white}, {right, y, white},
		{left, y + 128, mid}, {right, y + 128, mid}, {left, y + 256, black}, {right, y + 256, black})
	marker(left, y + (1 - self.l) * 256)

	local red, green, blue, alpha = unpack(self.value)
	local clear, solid = tocolor(red, green, blue, 0), tocolor(red, green, blue)
	left, right = x + alphaX, x + alphaX + barWidth + 1
	dxDrawPrimitive("trianglestrip", true, {left, y, clear}, {right, y, clear},
		{left, y + 255, solid}, {right, y + 255, solid})
	marker(left, y + alpha)

	for i, entry in ipairs(history) do
		local sx, sy, w, h = swatch(i)
		dxDrawRectangle(x + sx, y + sy, w, h, entry.tint, true)
	end
end
