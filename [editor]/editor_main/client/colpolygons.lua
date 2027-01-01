local editor = EditorState
local screenX, screenY = guiGetScreenSize()
local yellow, green, dark = tocolor(255, 220, 60), tocolor(111, 238, 164), tocolor(12, 19, 26, 215)

local function message(text)
	editor_gui.outputMessage(text, 255, 190, 70)
end

local function missingCoordinate(a, b, c)
	if a == b then return c end
	return a == c and b or a
end

local function fourthCorner(a, b, c)
	return missingCoordinate(a.x, b.x, c.x), missingCoordinate(a.y, b.y, c.y)
end

-- Rank the same guides we draw by cursor distance, including at oblique angles.
local guideColor = tocolor(110, 210, 255, 210)
local function waterGuide(draft, sx, sy, draw)
	local a, b, c = unpack(draft.points)
	local z = draft.z
	local cx, cy, cz = getCameraMatrix()
	local range = editor.maxSelectDistance
	local best, x, y = math.huge
	local function candidate(gx, gy, triangle)
		if math.abs(gx) > 3000 or math.abs(gy) > 3000 or math.abs(gx-a.x) > 5996 or math.abs(gy-a.y) > 5996 then return end
		if (gx-cx)^2 + (gy-cy)^2 + (z-cz)^2 > range^2 then return end
		local px, py = getScreenFromWorldPosition(gx, gy, z)
		if not px then return end
		local distance = (px-sx)^2 + (py-sy)^2
		if distance < best then best, x, y = distance, gx, gy end
		if draw then
			local size = (triangle or c) and 6 or 3
			dxDrawRectangle(px-size, py-size, size*2, size*2, dark)
			size = size-1
			dxDrawRectangle(px-size, py-size, size*2, size*2, triangle and green or guideColor)
		end
	end
	if c then
		candidate(fourthCorner(a,b,c))
		-- Clicking the first point closes a valid triangle, even with a
		-- fourth corner available. Preview that same action on hover.
		local fx, fy = getScreenFromWorldPosition(a.x, a.y, z)
		if fx and (fx-sx)^2 + (fy-sy)^2 <= 100 and Polygon.waterCorners(draft.points) then
			return a.x, a.y, z
		end
	elseif a.x ~= b.x and a.y ~= b.y then
		-- A diagonal fixes both remaining corners.
		local square = math.abs(a.x-b.x) == math.abs(a.y-b.y)
		candidate(a.x, b.y, square)
		candidate(b.x, a.y, square)
	else
		-- An edge leaves two perpendicular rows of possible rectangle corners.
		local horizontal = a.y == b.y
		local center = horizontal and cy or cx
		local origin = horizontal and a.y or a.x
		local length = math.abs(a.x-b.x) + math.abs(a.y-b.y)
		local first = math.max(-3000, 2*math.ceil((center-range)/2))
		local last = math.min(3000, 2*math.floor((center+range)/2))
		for v = first, last, 2 do
			if v ~= origin then
				local triangle = math.abs(v-origin) == length
				if horizontal then
					candidate(a.x, v, triangle)
					candidate(b.x, v, triangle)
				else
					candidate(v, a.y, triangle)
					candidate(v, b.y, triangle)
				end
			end
		end
	end
	return x, y, z
end

-- First click sets the preview plane. Every subsequent vertex uses that same
-- plane so a roof or passing vehicle cannot shift the point under the mouse.
function editor.polygonPoint(sx, sy, z, draw)
	local draft = editor.polygonDraft
	if draft and draft.water and #draft.points >= 2 then
		return waterGuide(draft, sx, sy, draw)
	end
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
		if draft and draft.searchlight then
			-- Keep the source selectable and put the spot directly on the target surface.
			if not draft.points[1] then z = z + 0.1 end
		else
			z = z + (draft and draft.water and 0.1 or 0.15)
		end
	end
	if (x-cx)^2 + (y-cy)^2 + (z-cz)^2 > editor.maxSelectDistance^2 then return end
	-- Round once from the ray hit. An intermediate snap can cross a grid boundary.
	if editor.polygonDraft and editor.polygonDraft.water then
		x, y = 2*math.floor(x/2+0.5), 2*math.floor(y/2+0.5)
		if math.abs(x) > 3000 or math.abs(y) > 3000 then return end
	elseif exports.editor_gui:sx_getOptionData("enablePrecisionSnap") then
		local step = tonumber(exports.editor_gui:sx_getOptionData("precisionLevel"))
		x, y = Movement.snap(x, step), Movement.snap(y, step)
	end
	return x, y, z
end

-- Searchlights use two independent surface hits, never a shared placement plane.
local function beamAim(start, x, y, z)
	local dx, dy, dz = x-start.x, y-start.y, z-start.z
	local length = math.sqrt(dx*dx + dy*dy + dz*dz)
	if length < 0.01 then return end
	local pitch = math.deg(math.atan2(math.sqrt(dx*dx + dy*dy), -dz))
	local yaw = math.deg(math.atan2(-dx, dy))
	return length, pitch, yaw
end

local function placeBeam(draft, sx, sy)
	local x, y, z = editor.polygonPoint(sx, sy)
	if not x then return message("Click a surface within selection range.") end
	local start = draft.points[1]
	if not start then
		draft.points[1] = {x=x, y=y, z=z}
		return
	end
	local length, pitch, yaw = beamAim(start, x, y, z)
	if not length then return message("Choose a target away from the source.") end
	editorCancelPolygon()
	return doCreateElement("editorSearchLight", draft.resource, {
		position = {start.x, start.y, start.z}, rotation = {pitch, 0, yaw}, length = length,
	}, false)
end

local function previewBeam(draft)
	local start = draft.points[1]
	if not start then return end
	local sx, sy = getScreenFromWorldPosition(start.x, start.y, start.z)
	if sx then dxDrawRectangle(sx-5, sy-5, 10, 10, yellow) end
	local u, v = getCursorPosition()
	if u and not editor_gui.guiGetMouseOverElement() then
		local x, y, z = editor.polygonPoint(u*screenX, v*screenY)
		if x then
			local length, pitch, yaw = beamAim(start, x, y, z)
			if length then
				local aim = draft.aim
				if not aim or aim.length ~= length or aim.rotX ~= pitch or aim.rotZ ~= yaw then
					draft.aim = {length=length, rotX=pitch, rotZ=yaw}
				end
				editor.updateSearchLight(draft, draft.aim, start.x, start.y, start.z, getWorkingDimension(), getWorkingInterior())
				dxDrawLine3D(start.x, start.y, start.z, x, y, z, yellow, 2)
				dxDrawRectangle(u*screenX-4, v*screenY-4, 8, 8, green)
				return
			end
		end
	end
	editor.stopLight(draft)
end

local function finish()
	local draft = editor.polygonDraft
	local points = draft.points
	if #points < 3 then return message("Place at least three points.") end
	if draft.water then
		local ring, _, x, y = Polygon.waterCorners(points)
		if not ring then
			if #points == 3 then
				return message("Water triangles need equal X and Y lengths at a right angle. Undo a point or finish a rectangle.")
			end
			table.remove(points)
			return message("Water needs a rectangle aligned with X and Y. Try the fourth corner again.")
		end
		editorCancelPolygon()
		return doCreateElement("water", draft.resource, {position={x,y,draft.z}, waterPoints=points, interior=0}, false)
	end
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
	if draft.searchlight then editor.stopLight(draft) end
	table.remove(draft.points)
	if #draft.points == 0 then draft.z = nil end
end

function editor.polygonClick(button, sx, sy)
	if editor.polygonDraft.searchlight then
		if button == "right" then return editorCancelPolygon() end
		if button == "left" then return placeBeam(editor.polygonDraft, sx, sy) end
		return
	end
	if button == "right" then return finish() end
	if button ~= "left" then return end
	local draft = editor.polygonDraft
	local points = draft.points
	if #points >= 3 and not draft.water then
		local fx, fy = getScreenFromWorldPosition(points[1].x, points[1].y, draft.z)
		if fx and (fx-sx)^2 + (fy-sy)^2 <= 100 then return finish() end
	end
	if #points >= Polygon.limit then return message("Polygon point limit reached. Press Enter to finish.") end
	local x, y, z = editor.polygonPoint(sx, sy, draft.z)
	if not x and draft.water and #points >= 2 then return message("Move the camera to bring a valid water corner into view.") end
	if not x then return message("Aim at a nearby surface or move the camera closer.") end
	if draft.water and #points == 3 and x == points[1].x and y == points[1].y then return finish() end
	for _, p in ipairs(points) do
		if (x-p.x)^2 + (y-p.y)^2 < 0.000001 then return message("That point is already placed.") end
	end
	if draft.water and #points == 1 and (math.abs(x-points[1].x) > 5996 or math.abs(y-points[1].y) > 5996) then
		return message("Water cannot span more than 5996 units.")
	end
	draft.z = z
	points[#points+1] = {x=x, y=y}
	if draft.water and #points == 4 then return finish() end
end

local function keyPressed(key, down)
	if not down or guiGetInputEnabled() or isMTAWindowActive() then return end
	if key == "escape" then editorCancelPolygon()
	elseif key == "backspace" then editor.undoPolygonPoint()
	elseif key == "enter" and not editor.polygonDraft.searchlight then finish()
	else return end
	cancelEvent()
end

local function renderDraft()
	local draft = editor.polygonDraft
	local points, z = draft.points, draft.z
	local text = draft.water and ("Water (%d/4)    XY grid: 2 units    Click: add    Enter / right click: triangle    Backspace: undo    Esc: cancel"):format(#points)
		or ("Polygon (%d)    Left click: add    Backspace: undo    Enter / right click: finish    Esc: cancel"):format(#points)
	if draft.searchlight then
		text = points[1] and "Searchlight    Click target    Backspace: change source    Esc: cancel"
			or "Searchlight    Click source    Esc: cancel"
	elseif draft.water and #points == 2 then
		text = "Water (2/4)    Green: triangle or rectangle    Blue: rectangle    Backspace: undo    Esc: cancel"
	elseif draft.water and #points == 3 then
		text = Polygon.waterCorners(points) and "Water (3/4)    Click: rectangle    Enter / right click: triangle    Backspace: undo    Esc: cancel"
			or "Water (3/4)    Click: finish rectangle    Backspace: undo    Esc: cancel"
	end
	local width = dxGetTextWidth(text, 1, "default-bold") + 24
	local left, top = (screenX - width) / 2, screenY - 106
	dxDrawRectangle(left, top, width, 28, dark)
	dxDrawText(text, left, top, left + width, top + 28, yellow, 1, "default-bold", "center", "center")
	if draft.searchlight then return previewBeam(draft) end
	for i, p in ipairs(points) do
		local prev = points[i-1]
		if prev and not draft.water then dxDrawLine3D(prev.x, prev.y, z, p.x, p.y, z, green, 3) end
		local sx, sy = getScreenFromWorldPosition(p.x, p.y, z)
		if sx then
			local size = i == 1 and 10 or 6
			dxDrawRectangle(sx-size, sy-size, size*2, size*2, dark)
			dxDrawRectangle(sx-size+2, sy-size+2, size*2-4, size*2-4, i == 1 and yellow or green)
		end
	end
	local u, v = getCursorPosition()
	local x, y, level
	if (z or draft.water) and u and not editor_gui.guiGetMouseOverElement() then
		x, y, level = editor.polygonPoint(u*screenX, v*screenY, z, true)
	end
	if draft.water and x then
		if #points < 2 then
			for gx = x-2, x+2, 2 do
				for gy = y-2, y+2, 2 do
					if (gx ~= x or gy ~= y) and math.abs(gx) <= 3000 and math.abs(gy) <= 3000 then
						local px, py = getScreenFromWorldPosition(gx, gy, level)
						if px then dxDrawRectangle(px-2, py-2, 4, 4, yellow) end
					end
				end
			end
		end
		local sx, sy = getScreenFromWorldPosition(x, y, level)
		if sx then
			local mx, my = u*screenX, v*screenY
			if (sx-mx)^2 + (sy-my)^2 > 64 then
				dxDrawLine(mx, my, sx, sy, yellow, 1)
			end
			dxDrawRectangle(sx-5, sy-5, 10, 10, dark)
			dxDrawRectangle(sx-3, sy-3, 6, 6, yellow)
		end
	end
	if not z then return end
	if draft.water then
		local preview = {unpack(points)}
		if x then
			for _, p in ipairs(points) do
				if x == p.x and y == p.y then x = nil break end
			end
			if x then preview[#preview+1] = {x=x, y=y} end
		end
		local ring = Polygon.waterCorners(preview)
		if #preview == 3 and not ring then
			local gx, gy = fourthCorner(unpack(preview))
			preview[4] = {x=gx, y=gy}
			ring = Polygon.waterCorners(preview)
		end
		local color = ring and green or #preview < 3 and yellow or tocolor(255, 90, 60)
		local outline = ring or preview
		local a = outline[#outline]
		for _, b in ipairs(outline) do
			dxDrawLine3D(a.x, a.y, z, b.x, b.y, z, color, 3)
			a = b
		end
		return
	end
	if x then
		local last = points[#points]
		dxDrawLine3D(last.x, last.y, z, x, y, z, yellow, 2)
		if #points >= 2 then dxDrawLine3D(x, y, z, points[1].x, points[1].y, z, yellow, 1) end
	end
end

function editorCancelPolygon()
	if not editor.polygonDraft then return end
	if editor.polygonDraft.searchlight then editor.stopLight(editor.polygonDraft) end
	editor.polygonDraft = nil
	removeEventHandler("onClientRender", root, renderDraft)
	removeEventHandler("onClientKey", root, keyPressed)
end

function editorBeginPointPlacement(resource, kind)
	if editor.polygonDraft then
		local same = editor.polygonDraft.kind == kind
		editorCancelPolygon()
		if same then return end
	end
	if editor.suspended then return false end
	if editor.selectedElement and not dropElement(true) then return false end
	if editor.mode ~= editor.CURSOR_MODE then setMode(editor.CURSOR_MODE) end
	editor.cancelClick()
	maybeCancelWorldBuildingMode("down")
	editor.polygonDraft = {resource = resource, points = {}, kind = kind, water = kind == "water", searchlight = kind == "editorSearchLight"}
	addEventHandler("onClientRender", root, renderDraft)
	addEventHandler("onClientKey", root, keyPressed)
	return true
end
addEventHandler("onEditorSuspended", root, editorCancelPolygon)
addEventHandler("onFreecamMode", root, editorCancelPolygon)
addEventHandler("syncMapSettings", root, function(_, changed)
	if changed then editorCancelPolygon() end
end)
