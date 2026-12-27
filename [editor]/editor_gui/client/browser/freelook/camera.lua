-- Created by norby89, based on freecam by eAi.
local look = GUIState.browser.look
local preview = GUIState.browser.preview
local yaw, pitch = 0, 0
local distance
local zoomSpeed = 0.1
local maxPitch = 188 / 120

function look.prepare(resetAngles)
	distance = look.distance
	if resetAngles then
		yaw = math.pi
		pitch = math.rad(15)
	end
end

function look.orbit(dx, dy)
	yaw = (yaw - dx / 120) % (2 * math.pi)
	pitch = math.max(-maxPitch, math.min(maxPitch, pitch + dy / 120))
end

function look.render()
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
