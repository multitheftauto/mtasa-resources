local editor = EditorState
local screenX, screenY = guiGetScreenSize()
local areas, nextRefresh = {}, 0
local grip, drag, hovered
local yellow, cyan = tocolor(255, 220, 60), tocolor(92, 224, 255)
local dark = tocolor(15, 20, 25, 220)

-- Radar areas have no Z coordinate or stream events. Only track map-owned areas.
local function refresh()
	areas = {}
	for _, map in ipairs(getElementsByType("mapContainer", resourceRoot)) do
		for _, area in ipairs(getElementsByType("radararea", map)) do
			if not isElementLocal(area) and not getElementData(area, "edf:rep", false) then
				areas[area] = {}
			end
		end
	end
end

addEventHandler("onClientElementCreate", resourceRoot, function()
	if getElementType(source) == "radararea" then nextRefresh = 0 end
end)

addEventHandler("onClientElementDestroy", resourceRoot, function()
	areas[source] = nil
	if drag and drag.area == source then drag = nil end
end)

function editor.areaVisible(area, dimension)
	local point = areas[area]
	return point and point.sx and getElementDimension(area) == dimension
end

function editor.handlePosition(element)
	if Polygon.isShape(getElementType(element)) then return editor.shapePosition(element) end
	local point = areas[element]
	if point and point.z then return point.x, point.y, point.z end
	return getElementPosition(element)
end

local function pointer()
	if editor.mode == editor.CAMERA_MODE then return screenX / 2, screenY / 2 end
	local u, v = getCursorPosition()
	if u then return u * screenX, v * screenY end
end

-- Only the centre handle and narrow perimeter intercept clicks.
function editor.targetRadarArea(cx, cy, cz, tx, ty, tz)
	hovered = nil
	if not next(areas) or editor.selectWorldBuilding or editor.suspended then return end
	local sx, sy = pointer()
	if not sx then return end
	local best, hx, hy, hz = editor.maxSelectDistance ^ 2
	local dimension = getWorkingDimension()
	for area, point in pairs(areas) do
		if point.z and getElementDimension(area) == dimension then
			local x, y, z = point.x, point.y, point.z
			local hit = point.sx and math.abs(sx - point.sx) <= 18 and math.abs(sy - point.sy) <= 18
			if not hit and tz ~= cz then
				local t = (z - cz) / (tz - cz)
				if t > 0 and t <= 1 then
					x, y = cx + t * (tx - cx), cy + t * (ty - cy)
					local dx = math.abs(x - point.x) - math.abs(point.w) / 2
					local dy = math.abs(y - point.y) - math.abs(point.h) / 2
					local tolerance = math.max(0.08, getDistanceBetweenPoints3D(cx, cy, cz, x, y, z) * 5 / screenY)
					hit = math.abs(math.max(dx, dy)) <= tolerance
				end
			end
			local distance = (x - cx)^2 + (y - cy)^2 + (z - cz)^2
			if hit and distance <= best then
				hovered, best, hx, hy, hz = area, distance, x, y, z
			end
		end
	end
	return hovered, hx, hy, hz
end

function editor.cancelAreaResize()
	drag = nil
end

-- Keep the origin fixed, including when dragging across it to a negative size.
local function resizeAt(sx, sy)
	local cx, cy, cz = getCameraMatrix()
	local tx, ty, tz = getWorldFromScreenPosition(sx, sy, 100)
	if not tx or tz == cz then return end
	local t = (drag.z - cz) / (tz - cz)
	if t <= 0 then return end
	local x, y = cx + t * (tx - cx), cy + t * (ty - cy)
	if (x - cx)^2 + (y - cy)^2 + (drag.z - cz)^2 > editor.maxSelectDistance ^ 2 then return end
	local w, h = x - drag.x, y - drag.y
	if exports.editor_gui:sx_getOptionData("enablePrecisionSnap") then
		local step = tonumber(exports.editor_gui:sx_getOptionData("precisionLevel"))
		w, h = Movement.snap(w, step), Movement.snap(h, step)
	end
	drag.w, drag.h = w, h
end

function editor.resizeArea(state, sx, sy)
	if state == "down" then
		if not grip or grip.area ~= editor.selectedElement or isMultiSelectDown()
			or math.abs(sx - grip.sx) > 9 or math.abs(sy - grip.sy) > 9 then return false end
		editor.cancelClick()
		drag = grip
		return true
	end
	if not drag then return false end
	local area = drag.area
	if area == editor.selectedElement and isElement(area) and (drag.w or (sx - drag.sx)^2 + (sy - drag.sy)^2 > 4) then
		resizeAt(sx, sy)
		local w, h = getRadarAreaSize(area)
		if drag.w and (w ~= drag.w or h ~= drag.h) then
			triggerServerEvent("syncProperties", localPlayer, {sizeX = w, sizeY = h}, {sizeX = drag.w, sizeY = drag.h}, area)
		end
	end
	drag = nil
	return true
end

local function draw(area, point, cx, cy, cz)
	local x, y = getElementPosition(area)
	local w, h = getRadarAreaSize(area)
	local resizing = drag and drag.area == area
	if resizing and drag.w then w, h = drag.w, drag.h end
	local mx, my = x + w / 2, y + h / 2
	local dx = math.max(0, math.abs(cx - mx) - math.abs(w) / 2)
	local dy = math.max(0, math.abs(cy - my) - math.abs(h) / 2)
	local range = editor.maxSelectDistance ^ 2
	if dx * dx + dy * dy > range then return end

	if not resizing and (mx ~= point.x or my ~= point.y or not point.ground) then
		point.ground = (getGroundPosition(mx, my, 1000) or 0) + 0.25
	end
	local z = resizing and drag.z or point.ground
	if dx * dx + dy * dy + (cz - z)^2 > range then return end
	point.x, point.y, point.z, point.w, point.h = mx, my, z, w, h
	local active = editor.selectedPart == area or Group.contains(area)
	local r, g, b, a = getRadarAreaColor(area)
	local edge = active and yellow or hovered == area and cyan or tocolor(r, g, b, 230)
	local fill = tocolor(r, g, b, math.min(a, active and 90 or 50))
	local right, top = x + w, y + h
	dxDrawPrimitive3D("trianglestrip", false, {x, y, z, fill}, {x, top, z, fill},
		{right, y, z, fill}, {right, top, z, fill})
	dxDrawLine3D(x, y, z, right, y, z, edge, 3)
	dxDrawLine3D(right, y, z, right, top, z, edge, 3)
	dxDrawLine3D(right, top, z, x, top, z, edge, 3)
	dxDrawLine3D(x, top, z, x, y, z, edge, 3)

	local sx, sy = getScreenFromWorldPosition(mx, my, z)
	if sx and (cx - mx)^2 + (cy - my)^2 + (cz - z)^2 <= range
		and (active or isLineOfSightClear(cx, cy, cz, mx, my, z, true, false, false, true, true)) then
		point.sx, point.sy = sx, sy
		dxDrawRectangle(sx - 18, sy - 18, 36, 36, edge)
		dxDrawRectangle(sx - 16, sy - 16, 32, 32, dark)
		dxDrawImage(sx - 15, sy - 15, 30, 30, "client/images/handles/radararea.png")
	end
	if editor.suspended or editor.selectedElement ~= area or Group.active or editor.mode ~= editor.CURSOR_MODE
		or editor.submode ~= editor.KEYBOARD_SUBMODE then return end
	local gx, gy = getScreenFromWorldPosition(right, top, z)
	if not gx or (right - cx)^2 + (top - cy)^2 + (z - cz)^2 > range then return end
	grip = {area = area, x = x, y = y, z = z, sx = gx, sy = gy}
	dxDrawRectangle(gx - 9, gy - 9, 18, 18, dark)
	dxDrawRectangle(gx - 7, gy - 7, 14, 14, yellow)
	local label = ("%.2f x %.2f"):format(w, h)
	dxDrawText(label, gx + 13, gy + 1, gx + 200, gy + 22, dark, 1, "default-bold")
	dxDrawText(label, gx + 12, gy, gx + 200, gy + 22, yellow, 1, "default-bold")
end

local function render()
	grip = nil
	-- Properties pauses world input while its controls preview live area changes.
	if editor.suspended then hovered, drag = nil, nil end
	if not editor.mode or (editor.suspended and editor.suspendReason ~= "properties")
		or getElementData(resourceRoot, "g_in_test") then
		if next(areas) then areas = {} end
		drag, nextRefresh = nil, 0
		return
	end
	local now = getTickCount()
	if now >= nextRefresh then
		refresh()
		nextRefresh = now + 1000
	end
	if not next(areas) then return end
	if not exports.editor_gui:sx_getOptionData("showRadarAreas") then
		areas, drag = {}, nil
		return
	end
	if drag then
		local sx, sy = pointer()
		if not sx or editor.selectedElement ~= drag.area or Group.active
			or editor.submode ~= editor.KEYBOARD_SUBMODE or editor.mode ~= editor.CURSOR_MODE then
			drag = nil
		elseif (sx - drag.sx)^2 + (sy - drag.sy)^2 > 4 or drag.w then
			resizeAt(sx, sy)
		end
	end
	local cx, cy, cz = getCameraMatrix()
	local dimension = getWorkingDimension()
	for area, point in pairs(areas) do
		point.sx, point.z = nil, nil
		if getElementDimension(area) == dimension then draw(area, point, cx, cy, cz) end
	end
end
addEventHandler("onClientRender", root, render, true, "high+1")
