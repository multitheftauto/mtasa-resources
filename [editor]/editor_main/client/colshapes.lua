local editor = EditorState
local vector = collisionTest.Vector3D
local screenX, screenY = guiGetScreenSize()
local shapes, nextRefresh = {}, 0
local grips, drag, hovered = {}, nil, nil
local normal, hover, selected = tocolor(111, 238, 164, 210), tocolor(88, 218, 255), tocolor(255, 220, 60)
local waterColor = tocolor(45, 172, 255, 230)
local dark = tocolor(15, 20, 25, 225)

-- Native water and editor collision shapes share picking and resize handles.
local function refresh()
	local previous = shapes
	shapes = {}
	for _, map in ipairs(getElementsByType("mapContainer", resourceRoot)) do
		for _, kind in ipairs({"editorColShape", "editorColPolygon", "water"}) do
			for _, element in ipairs(getElementsByType(kind, map)) do
				if not isElementLocal(element) and not getElementData(element, "edf:rep", false) then
					shapes[element] = previous[element] or {}
				end
			end
		end
	end
end

addEventHandler("onClientElementCreate", resourceRoot, function()
	if getElementType(source) == "water" or Polygon.isShape(getElementType(source)) then nextRefresh = 0 end
end)
addEventHandler("onClientElementDestroy", resourceRoot, function()
	shapes[source] = nil
	if drag and drag.element == source then drag = nil end
end)

function editor.shapeVisible(element, dimension)
	local shape = shapes[element]
	return shape and shape.sx and getElementDimension(element) == dimension
end

function editor.shapePosition(element)
	local shape = shapes[element]
	if shape and shape.sx then return shape.x, shape.y, shape.cz end
	return getElementPosition(element)
end

local function pointer()
	if editor.mode == editor.CAMERA_MODE then return screenX / 2, screenY / 2 end
	local x, y = getCursorPosition()
	if x then return x * screenX, y * screenY end
end

-- Test visible caps and walls only. An unlimited polygon keeps its flat preview.
local function intersectPolygon(s, start, finish)
	local x, y = start.x - s.x, start.y - s.y
	local dx, dy, dz = finish.x - start.x, finish.y - start.y, finish.z - start.z
	local best = math.huge
	local function cap(z)
		if dz == 0 then return end
		local t = (z - start.z) / dz
		if t > 0 and t <= 1 and t < best and Polygon.contains(s.points, x + t*dx, y + t*dy) then best = t end
	end
	cap(s.low or s.high or s.cz)
	if s.low and s.high and s.low < s.high then
		cap(s.high)
		local a = s.points[#s.points]
		for _, b in ipairs(s.points) do
			local ex, ey = b.x - a.x, b.y - a.y
			local det = dx*ey - dy*ex
			if det ~= 0 then
				local t = ((a.x-x)*ey - (a.y-y)*ex) / det
				local u = ((a.x-x)*dy - (a.y-y)*dx) / det
				local z = start.z + t*dz
				if t > 0 and t <= 1 and t < best and u >= 0 and u <= 1 and z >= s.low and z <= s.high then best = t end
			end
			a = b
		end
	end
	if best <= 1 then return vector:new(start.x + best*dx, start.y + best*dy, start.z + best*dz) end
end

local function intersect(s, start, finish)
	if s.waterOutline or s.kind == "Polygon" then return intersectPolygon(s, start, finish) end
	local center = vector:new(s.x, s.y, s.cz)
	if s.kind == "Sphere" then return collisionTest.Sphere(start, finish, center, s.radius) end
	if s.kind == "Tube" then return collisionTest.Cylinder(start, finish, center, s.radius, s.height) end
	if s.kind == "Cuboid" then
		local matrix = {{1,0,0}, {0,1,0}, {0,0,1}, {s.x,s.y,s.z}}
		return collisionTest.Box(start, finish, matrix, {-s.width/2, -s.depth/2, 0, s.width/2, s.depth/2, s.height})
	end
	if s.kind == "Rectangle" then return collisionTest.Rectangle(start, finish, center, s.width, s.depth) end
	local hit = collisionTest.Rectangle(start, finish, center, s.radius * 2, s.radius * 2)
	if hit and (hit.x - s.x)^2 + (hit.y - s.y)^2 <= s.radius^2 then return hit end
end

function editor.targetShape(cx, cy, cz, tx, ty, tz)
	hovered = nil
	if not next(shapes) or editor.polygonDraft or editor.suspended or editor.selectWorldBuilding then return end
	local x, y = pointer()
	if not x then return end
	local best, hx, hy, hz = editor.maxSelectDistance^2
	local start, finish
	if editor.sensitivityMode then
		start, finish = vector:new(cx, cy, cz), vector:new(tx, ty, tz)
	end
	for element, s in pairs(shapes) do
		if s.visible and getElementDimension(element) == getWorkingDimension() then
			local px, py, pz
			if s.sx and math.abs(x - s.sx) <= 18 and math.abs(y - s.sy) <= 18 then
				px, py, pz = s.x, s.y, s.cz
			elseif start then
				local hit = intersect(s, start, finish)
				if hit then px, py, pz = hit.x, hit.y, hit.z end
			end
			if px then
				local distance = (px - cx)^2 + (py - cy)^2 + (pz - cz)^2
				if distance <= best then best, hovered, hx, hy, hz = distance, element, px, py, pz end
			end
		end
	end
	return hovered, hx, hy, hz
end

local circle, points = {}, {}
for i = 0, 32 do
	local angle = i * math.pi / 16
	circle[i + 1] = {math.cos(angle), math.sin(angle)}
	points[i + 1] = {}
end

local function ring(s, z, color, plane)
	for i, unit in ipairs(circle) do
		local a, b = unit[1] * s.radius, unit[2] * s.radius
		local p = points[i]
		p[4] = color
		if plane == "xz" then p[1], p[2], p[3] = s.x + a, s.y, z + b
		elseif plane == "yz" then p[1], p[2], p[3] = s.x, s.y + a, z + b
		else p[1], p[2], p[3] = s.x + a, s.y + b, z end
	end
	dxDrawPrimitive3D("linestrip", false, unpack(points))
end

local function wireframe(s, color)
	local x, y, z = s.x, s.y, s.z
	if s.kind == "Sphere" then
		if dxDrawWiredSphere then return dxDrawWiredSphere(x, y, z, s.radius, color, 1.5, 1) end
		ring(s, z, color)
		ring(s, z, color, "xz")
		ring(s, z, color, "yz")
	elseif s.kind == "Circle" then
		ring(s, s.cz, color)
	elseif s.kind == "Tube" then
		ring(s, z, color)
		ring(s, z + s.height, color)
		for i = 1, 32, 4 do
			local a, b = x + circle[i][1] * s.radius, y + circle[i][2] * s.radius
			dxDrawLine3D(a, b, z, a, b, z + s.height, color, 2)
		end
	else
		local w, d = s.width / 2, s.depth / 2
		local function rectangle(level)
			dxDrawPrimitive3D("linestrip", false, {x-w,y-d,level,color}, {x+w,y-d,level,color},
				{x+w,y+d,level,color}, {x-w,y+d,level,color}, {x-w,y-d,level,color})
		end
		if s.kind == "Rectangle" then return rectangle(s.cz) end
		rectangle(z)
		rectangle(z + s.height)
		for i = -1, 1, 2 do
			for j = -1, 1, 2 do
				dxDrawLine3D(x+i*w, y+j*d, z, x+i*w, y+j*d, z+s.height, color, 2)
			end
		end
	end
end

-- Project the size axis onto the screen. Dragging changes just that property,
-- leaving the centre and the other dimensions fixed.
local function grip(element, s, field, dx, dy, dz)
	local base = field == "height" and s.z or s.cz
	local sx, sy = getScreenFromWorldPosition(s.x + dx, s.y + dy, base + dz)
	local ox, oy = getScreenFromWorldPosition(s.x, s.y, base)
	if not sx or not ox then return end
	local ax, ay = sx - ox, sy - oy
	if ax^2 + ay^2 < 16 then return end
	grips[#grips + 1] = {element = element, field = field, value = s[field], x = sx, y = sy, ax = ax, ay = ay}
	dxDrawRectangle(sx - 8, sy - 8, 16, 16, dark)
	dxDrawRectangle(sx - 6, sy - 6, 12, 12, selected)
	local text = ("%s %.2f"):format(field, s[field])
	dxDrawText(text, sx + 11, sy + 1, sx + 170, sy + 21, dark, 1, "default-bold")
	dxDrawText(text, sx + 10, sy, sx + 170, sy + 20, selected, 1, "default-bold")
end

local function vertexPoints(handle, x, y)
	local px, py = editor.polygonPoint(x, y, handle.z)
	if not px then return end
	local vertices = {unpack(handle.points)}
	vertices[handle.index] = {x = px - handle.ox, y = py - handle.oy}
	return vertices
end

local function drawPolygon(s, element, color)
	local vertices = s.points
	if drag and drag.element == element and drag.index then
		local x, y = pointer()
		if x then vertices = vertexPoints(drag, x, y) or vertices end
	end
	local editing = not s.waterOutline and not editor.suspended and not Group.active and element == editor.selectedElement
		and editor.mode == editor.CURSOR_MODE and editor.submode == editor.KEYBOARD_SUBMODE
	local prev = vertices[#vertices]
	for i, point in ipairs(vertices) do
		local x, y = s.x + point.x, s.y + point.y
		local px, py = s.x + prev.x, s.y + prev.y
		local level = s.low or s.high or s.cz
		dxDrawLine3D(px, py, level, x, y, level, color, 3)
		if s.low and s.high and s.low < s.high then
			dxDrawLine3D(px, py, s.high, x, y, s.high, color, 3)
			dxDrawLine3D(x, y, s.low, x, y, s.high, color, 2)
		end
		if editing then
			local sx, sy = getScreenFromWorldPosition(x, y, level)
			if sx then
				grips[#grips+1] = {element=element, x=sx, y=sy, ox=s.x, oy=s.y, z=level,
					index=i, points=s.points, value=s.encoded}
				dxDrawRectangle(sx-8, sy-8, 16, 16, dark)
				dxDrawRectangle(sx-6, sy-6, 12, 12, selected)
			end
		end
		prev = point
	end
end

local function resizeAt(x, y)
	local dx, dy = x - drag.startX, y - drag.startY
	local scale = (dx * drag.ax + dy * drag.ay) / (drag.ax^2 + drag.ay^2)
	local value = drag.value * (1 + scale)
	if exports.editor_gui:sx_getOptionData("enablePrecisionSnap") then
		value = Movement.snap(value, tonumber(exports.editor_gui:sx_getOptionData("precisionLevel")))
	end
	if drag.field == "sizeX" or drag.field == "sizeY" then
		return math.max(2, math.min(5996, 2 * math.floor(value / 2 + 0.5)))
	end
	return math.max(0.01, value)
end

function editor.cancelShapeResize()
	drag = nil
end

function editor.resizeShape(state, x, y)
	if state == "down" then
		if #grips == 0 or isMultiSelectDown() then return false end
		for _, handle in ipairs(grips) do
			if handle.element == editor.selectedElement and math.abs(x - handle.x) <= 9 and math.abs(y - handle.y) <= 9 then
				editor.cancelClick()
				drag = handle
				drag.startX, drag.startY = x, y
				return true
			end
		end
	elseif drag then
		if drag.element == editor.selectedElement and isElement(drag.element)
			and (x - drag.startX)^2 + (y - drag.startY)^2 > 4 then
			if drag.index then
				local vertices = vertexPoints(drag, x, y)
				if vertices and Polygon.valid(vertices) then
					triggerServerEvent("syncProperties", localPlayer, {points = drag.value},
						{points = Polygon.encode(vertices, 0, 0)}, drag.element)
				else
					editor_gui.outputMessage("Invalid polygon. Vertex restored.", 255, 190, 70)
				end
			else
				triggerServerEvent("syncProperties", localPlayer, {[drag.field] = drag.value}, {[drag.field] = resizeAt(x, y)}, drag.element)
			end
		end
		drag = nil
		return true
	end
end

local function draw(element, s, cx, cy, cz)
	local x, y, z = getElementPosition(element)
	local range = editor.maxSelectDistance^2
	if (x - cx)^2 + (y - cy)^2 > range then return end
	local elementType = getElementType(element)
	local polygon, water = elementType == "editorColPolygon", elementType == "water"
	local kind = water and "Rectangle" or polygon and "Polygon" or getElementData(element, "type", false)
	if not kind then return end
	s.x, s.y, s.z, s.kind = x, y, z, kind
	if polygon then
		local encoded = getElementData(element, "points", false)
		if s.encoded ~= encoded then
			s.encoded, s.points = encoded, Polygon.decode(encoded)
		end
		if not s.points then return end
		s.low = tonumber(getElementData(element, "minZ", false))
		s.high = tonumber(getElementData(element, "maxZ", false))
		if s.low and s.high and s.low > s.high then s.low, s.high = s.high, s.low end
	else
		if water then
			local x1, y1 = getWaterVertexPosition(element, 1)
			local x2, y2 = getWaterVertexPosition(element, 2)
			local x3, y3 = getWaterVertexPosition(element, 3)
			local x4, y4 = getWaterVertexPosition(element, 4)
			s.waterOutline = not (x4 and x1 == x3 and x2 == x4 and y1 == y2 and y3 == y4)
			if s.waterOutline then
				-- Convert native row order back to perimeter order.
				s.points = {{x=x1-x,y=y1-y}, {x=x2-x,y=y2-y}}
				if x4 then s.points[3] = {x=x4-x,y=y4-y} end
				s.points[#s.points+1] = {x=x3-x,y=y3-y}
			end
			s.sizeX, s.sizeY = x2-x1, y3-y1
		else
			s.radius = tonumber(getElementData(element, "radius", false)) or 3
			s.width = tonumber(getElementData(element, "width", false)) or 6
			s.depth = tonumber(getElementData(element, "depth", false)) or 6
			s.height = tonumber(getElementData(element, "height", false)) or 4
		end
		if drag and drag.element == element then
			local mx, my = pointer()
			if mx then s[drag.field] = resizeAt(mx, my) end
		end
	end
	if water then s.width, s.depth = s.sizeX, s.sizeY end
	local tall = kind == "Tube" or kind == "Cuboid"
	local flat = polygon or kind == "Circle" or (kind == "Rectangle" and not water)
	s.cz = z + (tall and s.height / 2 or flat and 0.15 or 0)
	if polygon then
		s.cz = s.low and s.high and (s.low + s.high) / 2 or s.low or s.high or s.cz
	end
	local distance = (x-cx)^2 + (y-cy)^2 + (s.cz-cz)^2
	if distance > range then return end
	s.visible = true
	local active = element == editor.selectedPart or Group.contains(element)
	local color = active and selected or element == hovered and hover or water and waterColor or normal
	if polygon or s.waterOutline then drawPolygon(s, element, color) else wireframe(s, color) end
	local sx, sy = getScreenFromWorldPosition(x, y, s.cz)
	if sx and (active or isLineOfSightClear(cx, cy, cz, x, y, s.cz, true, false, false, true, true)) then
		s.sx, s.sy = sx, sy
		dxDrawRectangle(sx - 18, sy - 18, 36, 36, color)
		dxDrawRectangle(sx - 16, sy - 16, 32, 32, dark)
		local icon = water and "water" or polygon and "colpolygon" or "colshape"
		dxDrawImage(sx - 15, sy - 15, 30, 30, "client/images/handles/" .. icon .. ".png")
	end
	if polygon or editor.suspended or Group.active or element ~= editor.selectedElement
		or editor.mode ~= editor.CURSOR_MODE or editor.submode ~= editor.KEYBOARD_SUBMODE then return end
	if water then
		if s.waterOutline then return end
		grip(element, s, "sizeX", s.width / 2, 0, 0)
		grip(element, s, "sizeY", 0, s.depth / 2, 0)
	elseif kind == "Cuboid" or kind == "Rectangle" then
		grip(element, s, "width", s.width / 2, 0, 0)
		grip(element, s, "depth", 0, s.depth / 2, 0)
	else
		grip(element, s, "radius", s.radius, 0, 0)
	end
	if tall then grip(element, s, "height", 0, 0, s.height) end
end

local function render()
	for i = #grips, 1, -1 do grips[i] = nil end
	if not editor.mode or (editor.suspended and editor.suspendReason ~= "properties")
		or getElementData(resourceRoot, "g_in_test") then
		if next(shapes) then shapes = {} end
		nextRefresh, drag = 0, nil
		return
	end
	local now = getTickCount()
	if now >= nextRefresh then
		refresh()
		nextRefresh = now + 1000
	end
	if not next(shapes) then drag = nil return end
	if editor.suspended or Group.active or editor.mode ~= editor.CURSOR_MODE or editor.submode ~= editor.KEYBOARD_SUBMODE
		or (drag and drag.element ~= editor.selectedElement) then drag = nil end
	local cx, cy, cz = getCameraMatrix()
	local dimension = getWorkingDimension()
	local enabled = exports.editor_gui:sx_getOptionData("showColShapes")
	if not enabled and drag and getElementType(drag.element) ~= "water" then drag = nil end
	for element, shape in pairs(shapes) do
		shape.visible, shape.sx = false, nil
		if (enabled or getElementType(element) == "water") and getElementDimension(element) == dimension then
			draw(element, shape, cx, cy, cz)
		end
	end
end
addEventHandler("onClientRender", root, render, true, "high+1")
