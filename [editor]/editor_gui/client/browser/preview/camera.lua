local browser = GUIState.browser
local preview = browser.preview

local frame = {}

function frame.vehicleID(element, z)
	local radius = getElementRadius(element)
	local distance = radius * 2.4
	local elevation = radius * 0.6
	local offset = radius * 0.2
	browser.look.distance = radius * 2
	setCameraMatrix(preview.x - distance, preview.y, z + elevation,
		preview.x, preview.y + offset, z)
end

function frame.objectID(element, z)
	local _, _, minZ, _, _, maxZ = getElementBoundingBox(element)
	local vertical = math.sqrt(minZ * minZ + maxZ * maxZ) * 2
	local radius = math.max(7, getElementRadius(element) * 2.1, vertical)
	local offset = radius * 0.2
	browser.look.distance = radius
	setCameraMatrix(preview.x - radius - offset, preview.y + offset, z + radius * 0.25,
		preview.x - offset, preview.y + offset, z)
end

function frame.skinID(element, z)
	browser.look.distance = 3
	setCameraMatrix(preview.x - 5, preview.y, z, preview.x, preview.y, z)
end

preview.frame = frame
