local editor = EditorState
local screenX, screenY = guiGetScreenSize()
local yellow, green, dark = tocolor(255, 220, 60), tocolor(111, 238, 164), tocolor(12, 19, 26, 215)

local function message(text)
	editor_gui.outputMessage(text, 255, 190, 70)
end

-- First click sets the preview plane. Every subsequent vertex uses that same
-- plane so a roof or passing vehicle cannot shift the point under the mouse.
function editor.polygonPoint(sx, sy, z)
	local cx, cy, cz = getCameraMatrix()
	local tx, ty, tz = getWorldFromScreenPosition(sx, sy, 1000)
	if not tx then return end
	local x, y
	if z then
		if tz == cz then return end
		local t = (z - cz) / (tz - cz)
		if t <= 0 then return end
		x, y = cx + t*(tx-cx), cy + t*(ty-cy)
	else
		local hit
		hit, x, y, z = processLineOfSight(cx, cy, cz, tx, ty, tz, true, false, false, true, true)
		local water, wx, wy, wz = testLineAgainstWater(cx, cy, cz, tx, ty, tz)
		if water and (not hit or (wz-cz)^2 < (z-cz)^2) then x, y, z = wx, wy, wz
		elseif not hit then return end
		z = z + 0.15
	end
	if (x-cx)^2 + (y-cy)^2 + (z-cz)^2 > editor.maxSelectDistance^2 then return end
	if exports.editor_gui:sx_getOptionData("enablePrecisionSnap") then
		local step = tonumber(exports.editor_gui:sx_getOptionData("precisionLevel"))
		x, y = Movement.snap(x, step), Movement.snap(y, step)
	end
	return x, y, z
end

local function finish()
	local draft = editor.polygonDraft
	local points = draft.points
	if #points < 3 then return message("Place at least three points.") end
	if not Polygon.valid(points) then return message("Avoid crossed edges, repeated points and zero-area polygons.") end
	local x, y = 0, 0
	for _, point in ipairs(points) do x, y = x + point.x, y + point.y end
	x, y = x / #points, y / #points
	local parameters = {position = {x, y, draft.z - 0.15}, points = Polygon.encode(points, x, y), interior = 0}
	editorCancelPolygon()
	doCreateElement("editorColPolygon", draft.resource, parameters, false)
end

function editor.undoPolygonPoint()
	local draft = editor.polygonDraft
	if #draft.points == 0 then return end
	table.remove(draft.points)
	if #draft.points == 0 then draft.z = nil end
end

function editor.polygonClick(button, sx, sy)
	if button == "right" then return finish() end
	if button ~= "left" then return end
	local draft = editor.polygonDraft
	local points = draft.points
	if #points >= 3 then
		local fx, fy = getScreenFromWorldPosition(points[1].x, points[1].y, draft.z)
		if fx and (fx-sx)^2 + (fy-sy)^2 <= 100 then return finish() end
	end
	if #points >= Polygon.limit then return message("Polygon point limit reached. Press Enter to finish.") end
	local x, y, z = editor.polygonPoint(sx, sy, draft.z)
	if not x then return message("Aim at a nearby surface or move the camera closer.") end
	for _, p in ipairs(points) do
		if (x-p.x)^2 + (y-p.y)^2 < 0.000001 then return message("That point is already in the polygon.") end
	end
	draft.z = z
	points[#points+1] = {x=x, y=y}
end

local function keyPressed(key, down)
	if not down or guiGetInputEnabled() or isMTAWindowActive() then return end
	if key == "escape" then editorCancelPolygon()
	elseif key == "backspace" then editor.undoPolygonPoint()
	elseif key == "enter" then finish()
	else return end
	cancelEvent()
end

local function renderDraft()
	local draft = editor.polygonDraft
	local points, z = draft.points, draft.z
	local text = ("Polygon (%d)    Left click: add    Backspace: undo    Enter / right click: finish    Esc: cancel"):format(#points)
	local width = dxGetTextWidth(text, 1, "default-bold") + 24
	local left, top = (screenX - width) / 2, screenY - 106
	dxDrawRectangle(left, top, width, 28, dark)
	dxDrawText(text, left, top, left + width, top + 28, yellow, 1, "default-bold", "center", "center")
	for i, p in ipairs(points) do
		local prev = points[i-1]
		if prev then dxDrawLine3D(prev.x, prev.y, z, p.x, p.y, z, green, 3) end
		local sx, sy = getScreenFromWorldPosition(p.x, p.y, z)
		if sx then
			local size = i == 1 and 10 or 6
			dxDrawRectangle(sx-size, sy-size, size*2, size*2, dark)
			dxDrawRectangle(sx-size+2, sy-size+2, size*2-4, size*2-4, i == 1 and yellow or green)
		end
	end
	local u, v = getCursorPosition()
	if not u or not z or editor_gui.guiGetMouseOverElement() then return end
	local x, y = editor.polygonPoint(u*screenX, v*screenY, z)
	if x then
		local last = points[#points]
		dxDrawLine3D(last.x, last.y, z, x, y, z, yellow, 2)
		if #points >= 2 then dxDrawLine3D(x, y, z, points[1].x, points[1].y, z, yellow, 1) end
	end
end

function editorCancelPolygon()
	if not editor.polygonDraft then return end
	editor.polygonDraft = nil
	removeEventHandler("onClientRender", root, renderDraft)
	removeEventHandler("onClientKey", root, keyPressed)
end

function editorBeginPolygon(resource)
	if editor.polygonDraft then return editorCancelPolygon() end
	if editor.suspended then return false end
	if editor.selectedElement and not dropElement(true) then return false end
	if editor.mode ~= editor.CURSOR_MODE then setMode(editor.CURSOR_MODE) end
	editor.cancelClick()
	maybeCancelWorldBuildingMode("down")
	editor.polygonDraft = {resource = resource, points = {}}
	addEventHandler("onClientRender", root, renderDraft)
	addEventHandler("onClientKey", root, keyPressed)
	return true
end
addEventHandler("onEditorSuspended", root, editorCancelPolygon)
addEventHandler("onFreecamMode", root, editorCancelPolygon)
addEventHandler("syncMapSettings", root, function(_, changed)
	if changed then editorCancelPolygon() end
end)
