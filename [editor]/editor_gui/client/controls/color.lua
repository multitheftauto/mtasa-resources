local function rgba(value)
	if type(value) == "number" then
		value = string.format(value > 0xFFFFFF and "#%08X" or "#%06X", value)
	end
	if type(value) == "string" then value = {getColorFromString(value)} end
	local result = {}
	for i = 1, 4 do
		local channel = type(value) == "table" and tonumber(value[i]) or 255
		result[i] = math.max(0, math.min(255, math.floor(channel)))
	end
	return result
end

local function rgbToHsl(r, g, b)
	r, g, b = r / 255, g / 255, b / 255
	local high, low = math.max(r, g, b), math.min(r, g, b)
	local light = (high + low) / 2
	if high == low then return 0, 0, light end
	local delta = high - low
	local saturation = delta / (light < 0.5 and high + low or 2 - high - low)
	local hue
	if high == r then
		hue = (g - b) / delta
	elseif high == g then
		hue = (b - r) / delta + 2
	else
		hue = (r - g) / delta + 4
	end
	return (hue % 6) / 6, saturation, light
end

local color = {
	default = {x = 0, y = 0, width = 200, height = 20, relative = false, value = "#ff0000ff"},
}
editingControl.register("color", color)
editingControl.colour = color

function color:hsl2rgb(h, s, l)
	local high = l < 0.5 and l * (s + 1) or l + s - l * s
	local low = 2 * l - high
	local function channel(t)
		t = t % 1
		if t < 1/6 then return low + (high - low) * t * 6 end
		if t < 1/2 then return high end
		if t < 2/3 then return low + (high - low) * (2/3 - t) * 6 end
		return low
	end
	return channel(h + 1/3), channel(h), channel(h - 1/3)
end

function color:constructor(info)
	local width, height = guiGetSize(info.parent, false)
	if not width then width, height = guiGetScreenSize() end
	local unitX = info.relative and 1 / width or 1
	local unitY = info.relative and 1 / height or 1
	local swatchWidth = info.width * 0.6
	local filler = string.rep("l", math.ceil(width / 2))
	self.GUI.test = {}
	-- Overlap the labels to make a solid swatch.
	for row = 0, math.ceil(info.height / (10 * unitY)) - 1 do
		local y = row * 7 * unitY
		for column = 0, 1 do
			local label = guiCreateLabel(info.x + column * unitX, info.y + y, swatchWidth,
				info.height - y, filler, info.relative, info.parent)
			table.insert(self.GUI.test, label)
		end
	end
	self.GUI.changeButton = guiCreateButton(info.x + info.width * 0.62, info.y,
		info.width * 0.38, info.height, "Change", info.relative, info.parent)
	self:addHandler("onClientGUIClick", self.GUI.changeButton, self.openSelect)
	self:setValue(info.value)
	return self
end

function color:update(value)
	self.value = value
	local r, g, b, a = unpack(self.value)
	for _, label in ipairs(self.GUI.test) do
		guiLabelSetColor(label, r, g, b)
		guiSetAlpha(label, a / 255)
	end
	if self.isSelectOpen then self:refreshChannels() end
	self:callChangeHandlers()
	return true
end

function color:setValue(value)
	local channels = rgba(value)
	self.h, self.s, self.l = rgbToHsl(unpack(channels))
	return self:update(channels)
end

function color:setHSL(h, s, l)
	self.h, self.s, self.l = h, s, l
	local r, g, b = self:hsl2rgb(h, s, l)
	return self:update(rgba({r * 255, g * 255, b * 255, self.value[4]}))
end

function color:getValue()
	return string.format("#%02X%02X%02X%02X", unpack(self.value))
end

function color:focus()
	self:openSelect()
	setCursorPosition(self:screenPosition(self.WGUI.selectWindow))
end
