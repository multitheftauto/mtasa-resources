local editor = EditorState
local kinds = {"object", "building", "vehicle", "ped", "pickup", "marker", "water", "blip", "editorEffect", "editorSound", "editorLight", "editorSearchLight", "radararea", "editorColShape", "editorColPolygon"}
local unstreamed = {building = true, editorEffect = true, editorSound = true, editorLight = true, editorSearchLight = true, water = true, blip = true, radararea = true, editorColShape = true, editorColPolygon = true}
local screenX, screenY = guiGetScreenSize()

local function inView(part, kind, dimension)
	if Polygon.isShape(kind) then return editor.shapeVisible(part, dimension) end
	if kind == "radararea" then return editor.areaVisible(part, dimension) end
	if kind == "blip" or kind == "editorEffect" or kind == "editorLight" or kind == "editorSearchLight" or kind == "editorSound" then return editor.blipVisible(part, dimension) end
	return getElementDimension(part) == dimension and (kind == "marker" or kind == "pickup"
		or kind == "water" or getElementInterior(part) == editor.workingInterior)
end

-- Project once per gesture. Map owners can have several streamed EDF representations.
local function candidates()
	local points, seen = {}, {}
	local cx, cy, cz = getCameraMatrix()
	local dimension = getWorkingDimension()
	local range = editor.maxSelectDistance ^ 2
	local function consider(part, kind)
		if not inView(part, kind, dimension) or isElementLocal(part) or isColPatchObject(part) then return end
		local owner = getElementData(part, "edf:rep") and edf.edfGetAncestor(part) or part
		if seen[owner] or owner == editor.selectedElement or Group.contains(owner) then return end
		seen[owner] = true
		local handle = Group.handleFor(owner)
		if not handle or getElementDimension(owner) ~= dimension then return end
		local x, y, z = editor.handlePosition(handle)
		if (x - cx)^2 + (y - cy)^2 + (z - cz)^2 > range then return end
		local sx, sy = getScreenFromWorldPosition(x, y, z)
		if sx then points[#points + 1] = {element = owner, part = part, kind = kind, x = sx, y = sy} end
	end

	for _, map in ipairs(getElementsByType("mapContainer", resourceRoot)) do
		for _, kind in ipairs(kinds) do
			for _, part in ipairs(getElementsByType(kind, map, not unstreamed[kind])) do
				consider(part, kind)
			end
		end
	end
	return points
end

local function inside(box, point)
	return point.x >= box.left and point.x <= box.right and point.y >= box.top and point.y <= box.bottom
end

local function drawBox()
	local box = editor.box
	local x, y = box.left, box.top
	local w, h = box.right - x, box.bottom - y
	local overflow = box.total > Group.limit
	local edge = overflow and tocolor(255, 131, 84) or tocolor(111, 236, 171)
	dxDrawRectangle(x, y, w, h, overflow and tocolor(255, 100, 50, 38) or tocolor(65, 211, 159, 38))
	dxDrawRectangle(x, y, w, 1, edge)
	dxDrawRectangle(x, box.bottom, w, 1, edge)
	dxDrawRectangle(x, y, 1, h, edge)
	dxDrawRectangle(box.right, y, 1, h, edge)
	for i = 1, math.min(#box.hits, Group.limit) do
		local point = box.hits[i]
		dxDrawRectangle(point.x - 4, point.y - 4, 8, 8, tocolor(0, 0, 0, 190))
		dxDrawRectangle(point.x - 3, point.y - 3, 6, 6, edge)
	end
	local label = overflow and (box.total .. " / " .. Group.limit .. " limit") or ("+" .. #box.hits .. "   |   " .. box.total .. " total")
	local left, top = math.min(x, screenX - 132), y >= 26 and y - 25 or math.min(y + 3, screenY - 24)
	dxDrawRectangle(left, top, 130, 22, tocolor(12, 18, 25, 220))
	dxDrawText(label, left, top, left + 130, top + 22, edge, 1, "default-bold", "center", "center")
end

function editor.updateBox(x, y)
	local box = editor.box
	if not box.points then
		box.points = candidates()
		box.initial = #getSelectedElements()
		addEventHandler("onClientRender", root, drawBox)
	end
	box.left, box.right = math.min(box.x, x), math.max(box.x, x)
	box.top, box.bottom = math.min(box.y, y), math.max(box.y, y)
	local hits, count = box.hits or {}, 0
	for _, point in ipairs(box.points) do
		if inside(box, point) then
			count = count + 1
			if count <= Group.limit then hits[count] = point end
		end
	end
	for i = #hits, count + 1, -1 do hits[i] = nil end
	box.hits = hits
	box.total = box.initial + count
end

function editor.cancelBox()
	if editor.box.points then removeEventHandler("onClientRender", root, drawBox) end
	editor.box = nil
end

function editor.commitBox(box)
	-- Only commit previewed hits. A player may have locked or removed one during the drag.
	if box.total > Group.limit then
		editor_gui.outputMessage("Select up to " .. Group.limit .. " elements.", 255, 180, 0)
		return
	end
	local dimension = getWorkingDimension()
	local additions = {}
	for _, point in ipairs(box.hits) do
		local part, kind, element = point.part, point.kind, point.element
		if isElement(part) and inView(part, kind, dimension) and (unstreamed[kind] or isElementStreamedIn(part))
			and Group.handleFor(element) and getElementDimension(element) == dimension then
			additions[#additions + 1] = element
		end
	end
	Group.addElements(additions)
end
