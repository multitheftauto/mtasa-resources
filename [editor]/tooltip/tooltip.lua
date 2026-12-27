local DEFAULT_FRAME_COUNT = 10
local FONT_SCALE, FONT_NAME = 1, "arial"
local black = {r = 0, g = 0, b = 0}
local yellow = {r = 255, g = 255, b = 128}
local rendering = false

local function isValidTooltip(tooltip)
	return isElement(tooltip) and getElementType(tooltip) == "__tooltip"
end

local function colorToTable(color, fallback)
	if type(color) ~= "number" then return fallback end
	color = math.floor(color)
	return {
		a = math.floor(color / 16777216),
		r = math.floor(color / 65536) % 256,
		g = math.floor(color / 256) % 256,
		b = color % 256,
	}
end

function SetPosition(tooltip, x, y)
	if not isValidTooltip(tooltip) or type(x) ~= "number" or type(y) ~= "number" then return false end
	local w, h = guiGetScreenSize()
	setElementData(tooltip, "x", math.floor(math.max(0, math.min(w, x))))
	setElementData(tooltip, "y", math.floor(math.max(0, math.min(h, y))))
	return true
end

function GetPosition(tooltip)
	if not isValidTooltip(tooltip) then return false end
	return getElementData(tooltip, "x"), getElementData(tooltip, "y")
end

function SetText(tooltip, text)
	if not isValidTooltip(tooltip) or type(text) ~= "string" then return false end
	local width, lines = 0, 0
	-- Include empty lines, even after a trailing newline.
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		width = math.max(width, dxGetTextWidth(line, FONT_SCALE, FONT_NAME))
		lines = lines + 1
	end
	setElementData(tooltip, "text", text)
	setElementData(tooltip, "width", width)
	setElementData(tooltip, "height", lines * dxGetFontHeight(FONT_SCALE, FONT_NAME))
	return true
end

function GetText(tooltip)
	return isValidTooltip(tooltip) and getElementData(tooltip, "text") or false
end

function Create(x, y, text, foreground, background, border)
	if type(x) ~= "number" or type(y) ~= "number" or type(text) ~= "string" then return false end
	local tooltip = createElement("__tooltip")
	SetPosition(tooltip, x, y)
	SetText(tooltip, text)
	setElementData(tooltip, "state", "hidden")
	setElementData(tooltip, "framesToFade", 0)
	setElementData(tooltip, "framesFaded", 0)
	setElementData(tooltip, "background", colorToTable(background, yellow))
	setElementData(tooltip, "foreground", colorToTable(foreground, black))
	setElementData(tooltip, "border", colorToTable(border, black))
	return tooltip
end

local function setTooltipColor(tooltip, key, color)
	if not isValidTooltip(tooltip) or type(color) ~= "number" then return false end
	setElementData(tooltip, key, colorToTable(color))
	return true
end

local function getTooltipColor(tooltip, key)
	if not isValidTooltip(tooltip) then return false end
	local color = getElementData(tooltip, key)
	return color.r, color.g, color.b
end

function SetForegroundColor(tooltip, color)
	return setTooltipColor(tooltip, "foreground", color)
end

function GetForegroundColor(tooltip)
	return getTooltipColor(tooltip, "foreground")
end

function SetBackgroundColor(tooltip, color)
	return setTooltipColor(tooltip, "background", color)
end

function GetBackgroundColor(tooltip)
	return getTooltipColor(tooltip, "background")
end

function SetBorderColor(tooltip, color)
	return setTooltipColor(tooltip, "border", color)
end

function GetBorderColor(tooltip)
	return getTooltipColor(tooltip, "border")
end

function GetState(tooltip)
	return isValidTooltip(tooltip) and getElementData(tooltip, "state") or false
end

-- Preserve the state strings returned by the original GetState API.
local function advanceFade(tooltip)
	local state = getElementData(tooltip, "state")
	if state == "visible" then return 255 end
	if state ~= "faddingin" and state ~= "faddingout" then return end
	local fadeIn = state == "faddingin"
	local total = getElementData(tooltip, "framesToFade")
	local frame = getElementData(tooltip, "framesFaded") + 1
	if frame >= total then
		setElementData(tooltip, "state", fadeIn and "visible" or "hidden")
		return fadeIn and 255 or false
	end
	setElementData(tooltip, "framesFaded", frame)
	local alpha = frame * 255 / total
	return math.floor(fadeIn and alpha or 255 - alpha)
end

local function drawColor(tooltip, key, alpha)
	local color = getElementData(tooltip, key)
	return tocolor(color.r, color.g, color.b, alpha)
end

local function drawTooltip(tooltip, alpha)
	local x, y = getElementData(tooltip, "x"), getElementData(tooltip, "y")
	local width = getElementData(tooltip, "width")
	local height = getElementData(tooltip, "height")
	local right, bottom = x + width + 6, y + height + 4
	local border = drawColor(tooltip, "border", alpha)
	local background = drawColor(tooltip, "background", alpha)
	local foreground = drawColor(tooltip, "foreground", alpha)
	dxDrawLine(x, y, right, y, border, 1, true)
	dxDrawLine(x, bottom, right, bottom, border, 1, true)
	dxDrawLine(x, y, x, bottom, border, 1, true)
	dxDrawLine(right, y, right, bottom, border, 1, true)
	dxDrawRectangle(x + 1, y + 1, width + 4, height + 2, background, true)
	dxDrawText(getElementData(tooltip, "text"), x + 3, y + 2, right - 3, bottom - 2,
		foreground, FONT_SCALE, FONT_NAME, "left", "top", false, false, true)
end

local function processTooltips()
	local visible = false
	for _, tooltip in ipairs(getElementsByType("__tooltip")) do
		local alpha = advanceFade(tooltip)
		if alpha then
			drawTooltip(tooltip, alpha)
			visible = true
		end
	end
	if not visible then
		removeEventHandler("onClientRender", root, processTooltips)
		rendering = false
	end
end

local function fade(tooltip, frames, state)
	frames = frames or DEFAULT_FRAME_COUNT
	if type(frames) ~= "number" or not isValidTooltip(tooltip) then return false end
	setElementData(tooltip, "state", state)
	setElementData(tooltip, "framesToFade", math.max(1, math.floor(frames)))
	setElementData(tooltip, "framesFaded", 0)
	if not rendering then
		addEventHandler("onClientRender", root, processTooltips)
		rendering = true
	end
	return true
end

function FadeIn(tooltip, frames)
	return fade(tooltip, frames, "faddingin")
end

function FadeOut(tooltip, frames)
	return fade(tooltip, frames, "faddingout")
end
