local screenX, screenY = guiGetScreenSize()
local font = "default-bold"
local fadeTime, moveDelay, moveSpeed = 350, 1700, 0.05
local message

local function renderMessage()
	local elapsed = getTickCount() - message.start
	local remaining = message.duration - elapsed
	if remaining <= 0 then
		removeEventHandler("onClientRender", root, renderMessage)
		message = nil
		return
	end

	local opacity = math.min(1, elapsed / fadeTime, remaining / fadeTime)
	local x = message.x
	if message.distance then
		local progress = math.max(0, elapsed - moveDelay) / (message.duration - moveDelay)
		x = x - message.distance * progress
	end
	local color = tocolor(message.r, message.g, message.b, 140 * opacity)
	dxDrawRectangle(0, message.y, screenX, screenY - message.y, color, true)
	dxDrawText(message.text, x, message.y, screenX, screenY, tocolor(0, 0, 0, 200 * opacity),
		1, font, "left", "center", false, false, true)
end

function outputMessage(text, r, g, b, time)
	if type(text) ~= "string" then
		if message then removeEventHandler("onClientRender", root, renderMessage) end
		message = nil
		return false
	end

	local width = dxGetTextWidth(text, 1, font)
	time = time or 5000
	if not message then addEventHandler("onClientRender", root, renderMessage) end
	message = {
		text = text, r = r or 255, g = g or 0, b = b or 0,
		start = getTickCount(), duration = time + fadeTime,
		x = (screenX - width) / 2, y = screenY - dxGetFontHeight(1, font) - 4,
	}
	if width > screenX then
		message.x = 5
		message.distance = width - screenX * 0.75
		message.duration = moveDelay + math.max(time, message.distance / moveSpeed)
	end
end

addEvent("doOutputMessage", true)
addEventHandler("doOutputMessage", root, outputMessage)
