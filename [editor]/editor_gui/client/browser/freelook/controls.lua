local look = GUIState.browser.look
local active = false
local zoomStep = 5
local minDistance = 2

local function mouseMove(_, _, x, y)
	if isMTAWindowActive() or isCursorShowing() then return end
	local width, height = guiGetScreenSize()
	look.orbit(x - width / 2, y - height / 2)
end

local function zoomIn()
	look.distance = math.max(minDistance, look.distance - zoomStep)
end

local function zoomOut()
	look.distance = look.distance + zoomStep
end

function look.enable(resetAngles)
	if active then return end
	look.prepare(resetAngles)
	addEventHandler("onClientRender", root, look.render)
	addEventHandler("onClientCursorMove", root, mouseMove)
	bindControl("browser_zoom_in", "down", zoomIn)
	bindControl("browser_zoom_out", "down", zoomOut)
	active = true
end

function look.disable()
	if not active then return end
	removeEventHandler("onClientRender", root, look.render)
	removeEventHandler("onClientCursorMove", root, mouseMove)
	unbindControl("browser_zoom_in", "down", zoomIn)
	unbindControl("browser_zoom_out", "down", zoomOut)
	active = false
end
