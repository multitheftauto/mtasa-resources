local browser = GUIState.browser
local preview = browser.preview

local period = 4000
local started = getTickCount()
local elapsed = 0
local rotating = false
preview.angle = 0

local function rotateObject(element, angle)
	-- Preserve the original offset for models with an off-centre origin.
	local minX, minY, minZ, maxX, maxY, maxZ = getElementBoundingBox(element)
	if not minX then return end
	local x = (minX + maxX) * 0.25
	local y = (minY + maxY) * 0.25
	local z = (minZ + maxZ) * 0.25
	local radians = math.rad(angle)
	local cos, sin = math.cos(radians), math.sin(radians)
	setElementPosition(element, preview.x - (x * cos - y * sin), preview.y - (x * sin + y * cos), preview.z - z)
	setElementRotation(element, 0, 0, angle)
end

local function rotate()
	local element = browser.mainElement
	if not isElement(element) then return end
	elapsed = getTickCount() - started
	preview.angle = (360 / period * elapsed) % 360
	if browser.elementType == "objectID" then
		rotateObject(element, preview.angle)
	elseif browser.elementType == "skinID" then
		setElementRotation(element, 0, 0, preview.angle, "default", true)
	else
		setElementRotation(element, 0, 0, preview.angle)
	end
end

function preview.startRotation(resume)
	if rotating then return end
	if resume then started = getTickCount() - elapsed end
	addEventHandler("onClientRender", root, rotate)
	rotating = true
end

function preview.stopRotation()
	if not rotating then return end
	removeEventHandler("onClientRender", root, rotate)
	rotating = false
end
