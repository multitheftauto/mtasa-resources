local editor = EditorState
local width, height = guiGetScreenSize()
local halfSize = 18
local blips, visible = {}, {}
local nextRefresh = 0
local normal, hover, selected = tocolor(230, 230, 230), tocolor(92, 224, 255), tocolor(255, 220, 60)
local background = tocolor(20, 22, 28, 220)

-- Blips do not stream. Refresh after bulk map loads as well as individual edits.
local function refresh()
	blips = {}
	for _, map in ipairs(getElementsByType("mapContainer", resourceRoot)) do
		for _, blip in ipairs(getElementsByType("blip", map)) do
			if not isElementLocal(blip) and not getElementData(blip, "edf:rep", false) then
				blips[blip] = {}
			end
		end
	end
end

addEventHandler("onClientElementCreate", resourceRoot, function()
	if getElementType(source) == "blip" then nextRefresh = 0 end
end)

addEventHandler("onClientElementDestroy", resourceRoot, function()
	blips[source] = nil
end)

function editor.blipVisible(blip, dimension)
	return blips[blip] and blips[blip].visible and getElementDimension(blip) == dimension
end

-- Draw distant icons first so the topmost icon wins overlapping clicks.
local function farther(a, b)
	return a.distance > b.distance
end

function editor.targetBlip()
	if #visible == 0 or editor.selectWorldBuilding or editor.suspended then return end
	local x, y = width / 2, height / 2
	if editor.mode == editor.CURSOR_MODE then
		x, y = getCursorPosition()
		if not x then return end
		x, y = x * width, y * height
	end
	for i = #visible, 1, -1 do
		local point = visible[i]
		if math.abs(x - point.x) <= halfSize and math.abs(y - point.y) <= halfSize
			and editor.blipVisible(point.element, getWorkingDimension()) then
			return point.element
		end
	end
end

local function render()
	for i = #visible, 1, -1 do
		visible[i].visible = false
		visible[i] = nil
	end
	if not editor.mode or editor.suspended or getElementData(resourceRoot, "g_in_test") then return end
	local now = getTickCount()
	if now >= nextRefresh then
		refresh()
		nextRefresh = now + 1000
	end
	if not next(blips) or not exports.editor_gui:sx_getOptionData("showBlips") then return end

	local cx, cy, cz = getCameraMatrix()
	local range, dimension = editor.maxSelectDistance ^ 2, getWorkingDimension()
	for blip, point in pairs(blips) do
		if getElementDimension(blip) == dimension then
			local x, y, z = getElementPosition(blip)
			local distance = (x - cx)^2 + (y - cy)^2 + (z - cz)^2
			if distance <= range then
				local sx, sy = getScreenFromWorldPosition(x, y, z)
				local active = blip == editor.selectedPart or Group.contains(blip)
				if sx and (active or isLineOfSightClear(cx, cy, cz, x, y, z, true, false, false, true, true)) then
					point.element, point.x, point.y = blip, sx, sy
					point.distance, point.active, point.visible = distance, active, true
					visible[#visible + 1] = point
				end
			end
		end
	end
	table.sort(visible, farther)
	local target = editor.targetBlip()
	for _, point in ipairs(visible) do
		local blip, x, y = point.element, point.x, point.y
		local edge = point.active and selected or blip == target and hover or normal
		dxDrawRectangle(x - halfSize, y - halfSize, halfSize * 2, halfSize * 2, edge)
		dxDrawRectangle(x - 16.5, y - 16.5, 33, 33, background)
		local icon = getBlipIcon(blip)
		if icon == 0 then
			local r, g, b = getBlipColor(blip)
			dxDrawCircle(x, y, 10.5, 0, 360, tocolor(r, g, b))
		else
			dxDrawImage(x - 15, y - 15, 30, 30, ":editor_gui/client/images/blips/" .. icon .. ".png")
		end
	end
end
addEventHandler("onClientRender", root, render, true, "high")
