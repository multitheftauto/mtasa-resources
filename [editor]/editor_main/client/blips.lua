local editor = EditorState
local width, height = guiGetScreenSize()
local halfSize = 18
local blips, visible = {}, {}
local nextRefresh = 0
local normal, hover, selected = tocolor(230, 230, 230), tocolor(92, 224, 255), tocolor(255, 220, 60)
local background = tocolor(20, 22, 28, 220)

local function stopPoint(point)
	if point.emitter then editor.stopParticle(point) end
	if point.lamp or point.beam then editor.stopLight(point) end
	if point.speaker then editor.stopSoundPoint(point) end
end

-- Blips, sounds, lights and particle emitters share screen-space selection handles.
local function refresh()
	local old = blips
	blips = {}
	for _, map in ipairs(getElementsByType("mapContainer", resourceRoot)) do
		for _, kind in ipairs({"blip", "editorEffect", "editorSound", "editorLight", "editorSearchLight"}) do
			for _, element in ipairs(getElementsByType(kind, map)) do
				if not isElementLocal(element) and not getElementData(element, "edf:rep", false) then
					blips[element] = old[element] or {
						emitter = kind == "editorEffect", speaker = kind == "editorSound", lamp = kind == "editorLight",
						beam = kind == "editorSearchLight",
					}
					old[element] = nil
				end
			end
		end
	end
	for _, point in pairs(old) do
		stopPoint(point)
	end
end

addEventHandler("onClientElementCreate", resourceRoot, function()
	local kind = getElementType(source)
	if kind == "blip" or kind == "editorEffect" or kind == "editorSound" or kind == "editorLight" or kind == "editorSearchLight" then nextRefresh = 0 end
end)

addEventHandler("onClientElementDataChange", resourceRoot, function(key)
	local point = blips[source]
	if point and point.speaker and (key == "url" or key == "container" or key == "bankId" or key == "soundId"
		or key == "looped" or key == "maxDistance" or key == "volume" or key == "speed") then
		editor.stopSoundPoint(point)
		point.settings = nil
	end
	if point and (point.lamp or point.beam) and (key == "length" or key == "renderSpot"
		or key == "startRadius" or key == "endRadius" or key == "lightType" or key == "color" or key == "radius"
		or key == "rotX" or key == "rotY" or key == "rotZ") then
		point.settings = nil
	end
	if point and point.emitter and (key == "effect" or key == "speed" or key == "density"
		or key == "drawDistance" or key == "rotX" or key == "rotY" or key == "rotZ") then
		point.settings = nil
	end
end)

addEventHandler("onClientElementDestroy", resourceRoot, function()
	local point = blips[source]
	if point then stopPoint(point) end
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

-- A light may not illuminate the surface under the cursor. Show its actual
-- radius and the spotlight's aim independently of GTA's lighting pass.
local guideColor = tocolor(255, 220, 85, 155)
local aimColor = tocolor(255, 242, 165, 240)
local circle = {}
for i = 0, 32 do
	local angle = i * math.pi / 16
	circle[i] = {math.cos(angle), math.sin(angle)}
end

local function drawLightGuide(point, x, y, z)
	local radius = point.radius
	if not radius then return end
	local a, b = radius, 0
	for i = 1, 32 do
		local u, v = circle[i][1] * radius, circle[i][2] * radius
		dxDrawLine3D(x+a, y+b, z, x+u, y+v, z, guideColor, 1)
		dxDrawLine3D(x+a, y, z+b, x+u, y, z+v, guideColor, 1)
		dxDrawLine3D(x, y+a, z+b, x, y+u, z+v, guideColor, 1)
		a, b = u, v
	end
	if point.mode == 1 then
		dxDrawLine3D(x, y, z, x+radius*point.dx, y+radius*point.dy, z+radius*point.dz, aimColor, 3)
	end
end

local function render()
	for i = #visible, 1, -1 do
		visible[i].visible = false
		visible[i] = nil
	end
	if not editor.mode or (editor.suspended and editor.suspendReason ~= "properties") or getElementData(resourceRoot, "g_in_test") then
		if next(blips) then
			for _, point in pairs(blips) do
				stopPoint(point)
			end
			blips, nextRefresh = {}, 0
		end
		return
	end
	local now = getTickCount()
	if now >= nextRefresh then
		refresh()
		nextRefresh = now + 1000
	end
	if not next(blips) then return end
	local showBlips = not editor.suspended and exports.editor_gui:sx_getOptionData("showBlips")
	local interior = getWorkingInterior()

	local cx, cy, cz = getCameraMatrix()
	local range, dimension = editor.maxSelectDistance ^ 2, getWorkingDimension()
	for blip, point in pairs(blips) do
		local visibleHere = getElementDimension(blip) == dimension
		if point.speaker then
			visibleHere = visibleHere and getElementInterior(blip) == interior
			if visibleHere and not editor.suspended then
				point.settings = point.settings or getAllElementData(blip)
				editor.updateSoundPoint(point, blip, cx, cy, cz)
			elseif point.entered then
				editor.stopSoundPoint(point)
			end
		elseif point.emitter or point.lamp or point.beam then
			visibleHere = visibleHere and getElementInterior(blip) == interior
			if visibleHere then
				point.settings = point.settings or getAllElementData(blip)
				local x, y, z = getElementPosition(blip)
				if point.beam then
					editor.updateSearchLight(point, point.settings, x, y, z, dimension, interior)
					if blip == editor.selectedPart and point.light then
						dxDrawLine3D(x, y, z, point.tx, point.ty, point.tz, aimColor, 2)
						local sx, sy = getScreenFromWorldPosition(point.tx, point.ty, point.tz)
						if sx then dxDrawRectangle(sx-4, sy-4, 8, 8, selected) end
					end
				elseif point.lamp then
					editor.updateLight(point, point.settings, x, y, z, dimension, interior)
					if blip == editor.selectedPart then drawLightGuide(point, x, y, z) end
				else
					editor.updateParticle(point, point.settings, x, y, z, dimension, interior, now)
				end
			elseif point.particle or point.light then
				stopPoint(point)
			end
		end
		if visibleHere and (point.emitter or point.speaker or point.lamp or point.beam or showBlips) then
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
		local icon = not point.emitter and not point.speaker and not point.lamp and not point.beam and getBlipIcon(blip)
		if point.beam then
			dxDrawImage(x - 15, y - 15, 30, 30, "client/images/handles/searchlight.png")
		elseif point.lamp then
			dxDrawImage(x - 15, y - 15, 30, 30, "client/images/handles/light.png")
		elseif point.speaker then
			dxDrawImage(x - 15, y - 15, 30, 30, "client/images/handles/speaker.png")
		elseif point.emitter then
			dxDrawImage(x - 15, y - 15, 30, 30, "client/images/handles/flame.png")
		elseif icon == 0 then
			local r, g, b = getBlipColor(blip)
			dxDrawCircle(x, y, 10.5, 0, 360, tocolor(r, g, b))
		else
			dxDrawImage(x - 15, y - 15, 30, 30, ":editor_gui/client/images/blips/" .. icon .. ".png")
		end
	end
end
addEventHandler("onClientRender", root, render, true, "high")
