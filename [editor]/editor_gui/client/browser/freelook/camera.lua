-- Created by norby89, based on freecam by eAi.
local look = GUIState.browser.look
local preview = GUIState.browser.preview
local yaw, pitch = 0, 0
local distance
local zoomSpeed = 0.1
local maxPitch = 188 / 120

local function prepare(resetAngles)
	distance = look.distance
	if resetAngles then
		yaw = math.pi
		pitch = math.rad(15)
	end
end

local function mouseMove(_, _, x, y)
	if isMTAWindowActive() or isCursorShowing() then return end
	local dx, dy = x - GUIState.screenX / 2, y - GUIState.screenY / 2
	yaw = (yaw - dx / 120) % (2 * math.pi)
	pitch = math.max(-maxPitch, math.min(maxPitch, pitch + dy / 120))
end

local function render()
	local delta = look.distance - distance
	if math.abs(delta) >= 0.1 then
		distance = distance + delta * zoomSpeed
	end

	local horizontal = math.cos(pitch) * distance
	local x = preview.x + math.cos(yaw) * horizontal
	local y = preview.y + math.sin(yaw) * horizontal
	local z = preview.z + math.sin(pitch) * distance
	setCameraMatrix(x, y, z, preview.x, preview.y, preview.z)
end

local active = false
local zoomStep = 5
local minDistance = 2

local function zoomIn()
	look.distance = math.max(minDistance, look.distance - zoomStep)
end

local function zoomOut()
	look.distance = look.distance + zoomStep
end

function look.enable(resetAngles)
	if active then return end
	prepare(resetAngles)
	addEventHandler("onClientRender", root, render)
	addEventHandler("onClientCursorMove", root, mouseMove)
	bindControl("browser_zoom_in", "down", zoomIn)
	bindControl("browser_zoom_out", "down", zoomOut)
	active = true
end

function look.disable()
	if not active then return end
	removeEventHandler("onClientRender", root, render)
	removeEventHandler("onClientCursorMove", root, mouseMove)
	unbindControl("browser_zoom_in", "down", zoomIn)
	unbindControl("browser_zoom_out", "down", zoomOut)
	active = false
end
