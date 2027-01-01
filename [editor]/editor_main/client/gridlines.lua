local attachedToElement

function showGridlines(element)
	attachedToElement = element
	return true
end

-- Transform a local point using the three basis rows and translation from MTA.
local function worldPoint(m, x, y, z, ox, oy, oz)
	if not m then return {ox + x, oy + y, oz + z} end
	return {
		x * m[1][1] + y * m[2][1] + z * m[3][1] + m[4][1],
		x * m[1][2] + y * m[2][2] + z * m[3][2] + m[4][2],
		x * m[1][3] + y * m[2][3] + z * m[3][3] + m[4][3],
	}
end

local function getCorners(element, m, x, y, z)
	local minX, minY, minZ, maxX, maxY, maxZ = edf.edfGetElementBoundingBox(element)
	if not minX then
		local radius = edf.edfGetElementRadius(element)
		if not radius then return end
		minX, minY, minZ, maxX, maxY, maxZ = -radius, -radius, -radius, radius, radius, radius
	end
	if not (minY and minZ and maxX and maxY and maxZ) then return end

	-- Match CClientStreamElement's half-centre adjustment for off-centre bounds.
	local cx, cy, cz = (minX + maxX) * 0.25, (minY + maxY) * 0.25, (minZ + maxZ) * 0.25
	minX, minY, minZ = minX - cx, minY - cy, minZ - cz
	maxX, maxY, maxZ = maxX - cx, maxY - cy, maxZ - cz
	return {
		worldPoint(m, minX, minY, minZ, x, y, z),
		worldPoint(m, maxX, minY, minZ, x, y, z),
		worldPoint(m, maxX, maxY, minZ, x, y, z),
		worldPoint(m, minX, maxY, minZ, x, y, z),
		worldPoint(m, minX, minY, maxZ, x, y, z),
		worldPoint(m, maxX, minY, maxZ, x, y, z),
		worldPoint(m, maxX, maxY, maxZ, x, y, z),
		worldPoint(m, minX, maxY, maxZ, x, y, z),
	}
end

local edges = {
	{1,2}, {2,3}, {3,4}, {4,1},
	{5,6}, {6,7}, {7,8}, {8,5},
	{1,5}, {2,6}, {3,7}, {4,8},
}

local function drawBox(corners, color, dx, dy, dz)
	for _, edge in ipairs(edges) do
		local a, b = corners[edge[1]], corners[edge[2]]
		dxDrawLine3D(a[1] + dx, a[2] + dy, a[3] + dz, b[1] + dx, b[2] + dy, b[3] + dz, color, 2)
	end
end

local function samePoint(a, b)
	return a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

-- Preserve the original face traversal when corners tie for furthest distance.
local faceOrder = {4, 8, 7, 3, 1, 5, 6, 2}

local function drawSelection(corners, x, y, z)
	local camX, camY, camZ = getCameraMatrix()
	local thickness = 100 / getDistanceBetweenPoints3D(camX, camY, camZ, x, y, z) * 1.2
	local screen, furthest, distance = {}, {}, 0
	for _, index in ipairs(faceOrder) do
		local point = corners[index]
		local sx, sy = getScreenFromWorldPosition(point[1], point[2], point[3], 10)
		if not sx then return end
		screen[index] = {sx, sy}
		local d = getDistanceBetweenPoints3D(camX, camY, camZ, unpack(point))
		if d > distance then furthest, distance = point, d end
	end

	local color = tocolor(200, 0, 0, 180)
	for _, edge in ipairs(edges) do
		local i, j = faceOrder[edge[1]], faceOrder[edge[2]]
		if not samePoint(corners[i], furthest) and not samePoint(corners[j], furthest) then
			local a, b = screen[i], screen[j]
			dxDrawLine(a[1], a[2], b[1], b[2], color, thickness, false)
		end
	end
end

local function drawAxes(element, m)
	local x, y, z = getElementPosition(element)
	local sx, sy = getScreenFromWorldPosition(x, y, z, 10)
	if not sx then return end
	local camX, camY, camZ = getCameraMatrix()
	local thickness = 100 / getDistanceBetweenPoints3D(camX, camY, camZ, x, y, z) * 0.8
	local radius = (tonumber(edf.edfGetElementRadius(element)) or 0.3) * 1.2
	local function axis(dx, dy, dz, color)
		local point = worldPoint(m, dx, dy, dz, x, y, z)
		local tx, ty = getScreenFromWorldPosition(point[1], point[2], point[3], 10)
		if tx then dxDrawLine(sx, sy, tx, ty, color, thickness, false) end
	end
	axis(radius, 0, 0, tocolor(200, 0, 0, 200))
	axis(0, radius, 0, tocolor(0, 200, 0, 200))
	axis(0, 0, radius, tocolor(0, 0, 200, 200))
end

local function movementOffset(element)
	local x = tonumber(edf.edfGetElementProperty(element, "moveX")) or 0
	local y = tonumber(edf.edfGetElementProperty(element, "moveY")) or 0
	local z = tonumber(edf.edfGetElementProperty(element, "moveZ")) or 0
	if x ~= 0 or y ~= 0 or z ~= 0 then return x, y, z end
end

local function drawMovement(element, corners, dx, dy, dz)
	local speed = tonumber(edf.edfGetElementProperty(element, "moveSpeed")) or 1
	if speed <= 0 then speed = 1 end
	local delay = math.max(0, tonumber(edf.edfGetElementProperty(element, "moveDelay")) or 0)
	local duration = math.max(1, getDistanceBetweenPoints3D(0, 0, 0, dx, dy, dz) / speed * 1000)
	local phase = getTickCount() % (2 * (duration + delay))
	local progress
	if phase < delay then
		progress = 0
	elseif phase < delay + duration then
		progress = (phase - delay) / duration
	elseif phase < 2 * delay + duration then
		progress = 1
	else
		progress = 1 - (phase - 2 * delay - duration) / duration
	end
	drawBox(corners, tocolor(255, 255, 255, 100), dx * progress, dy * progress, dz * progress)
	drawBox(corners, tocolor(255, 255, 0, 200), dx, dy, dz)
end

-- HSV to RGB conversion
local function hsvToRgb(h, s, v)
	local r, g, b

	local i = math.floor(h * 6)
	local f = h * 6 - i
	local p = v * (1 - s)
	local q = v * (1 - f * s)
	local t = v * (1 - (1 - f * s))

	i = i % 6

	if i == 0 then r, g, b = v, t, p
	elseif i == 1 then r, g, b = q, v, p
	elseif i == 2 then r, g, b = p, v, t
	elseif i == 3 then r, g, b = p, q, v
	elseif i == 4 then r, g, b = t, p, v
	elseif i == 5 then r, g, b = v, p, q
	end

	return r*255, g*255, b*255
end

local function renderHoverOverGridLines()
	if not exports.editor_gui:sx_getOptionData("enableHoverBoundingBox") or exports.editor_gui:isTesting() then return end
	if EditorState.suspended or guiGetInputEnabled() or isMTAWindowActive() then return end
	if EditorState.mode == EditorState.CURSOR_MODE and editor_gui.guiGetMouseOverElement() then return end
	local element = getTargetedElement()
	if not isElement(element) or getElementDimension(element) ~= getElementDimension(localPlayer) then return end
	local kind = getElementType(element)
	if kind == "blip" or kind == "editorEffect" or kind == "editorLight" or kind == "editorSearchLight" or kind == "editorSound" or kind == "water" or kind == "radararea" or Polygon.isShape(kind) then return end
	if element == attachedToElement and exports.editor_gui:sx_getOptionData("enableBox") then return end

	local x, y, z = edf.edfGetElementPosition(element)
	if not x then return end
	local m = kind ~= "pickup" and getElementMatrix(element)
	local corners = getCorners(element, m, x, y, z)
	if corners then
		local r, g, b = hsvToRgb(getTickCount() / 2000 % 1, 1, 1)
		drawBox(corners, tocolor(r, g, b, 255), 0, 0, 0)
	end
end

local function renderGridlines()
	if not edf or not edf.edfGetElementPosition then return end
	if not editor_gui or not editor_gui.sx_getOptionData then return end
	renderHoverOverGridLines()
	local element = attachedToElement
	if not isElement(element) or getElementDimension(element) ~= getElementDimension(localPlayer) then return end
	local kind = getElementType(element)
	local box = exports.editor_gui:sx_getOptionData("enableBox")
	local axes = exports.editor_gui:sx_getOptionData("enableXYZlines")
	local dx, dy, dz
	if kind == "object" then dx, dy, dz = movementOffset(element) end
	if not box and not axes and not dx then return end

	local m = getElementMatrix(element)
	local corners
	if box or dx then
		local x, y, z = edf.edfGetElementPosition(element)
		if x then corners = getCorners(element, kind ~= "pickup" and m, x, y, z) end
		if box and corners then drawSelection(corners, x, y, z) end
	end
	if axes then drawAxes(element, m) end
	if dx and corners then drawMovement(element, corners, dx, dy, dz) end
end
addEventHandler("onClientRender", root, renderGridlines)
