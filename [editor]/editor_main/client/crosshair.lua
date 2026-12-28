local editor = EditorState

local g_screenX, g_screenY = guiGetScreenSize ()

local g_targetedElement
local g_targetedPart

local CROSSHAIR_NOTHING = 1
local CROSSHAIR_WORLD = 2
local CROSSHAIR_WATER = 3
local CROSSHAIR_MOUSEOVER = 4
local CROSSHAIR_SENSITIVE = 5
local g_showCrosshair = true

local g_mouseOver = true

local INFO_COLOR = -3618561
local INFO_SCALE,INFO_FONT = 1,"default"

local DRAG_CAMERA_MINIMAL_DISTANCE = 2

local colors = {
	[CROSSHAIR_NOTHING] = tocolor(255, 255, 255, 102),
	[CROSSHAIR_WORLD] = tocolor(255, 255, 255, 255),
	[CROSSHAIR_WATER] = tocolor(80, 203, 227, 255),
	[CROSSHAIR_MOUSEOVER] = tocolor(191, 203, 134, 255),
	[CROSSHAIR_SENSITIVE] = tocolor(255, 0, 0, 255),
}

function setCrosshairState(state)
	if not g_showCrosshair then return end
	dxDrawImage(g_screenX / 2 - 16, g_screenY / 2 - 16, 32, 32, "client/images/crosshair.png", 0, 0, 0, colors[state] or colors[CROSSHAIR_NOTHING], false)
end

function setCursorCrosshairState(state)
	if state == CROSSHAIR_NOTHING or state == CROSSHAIR_WORLD then return end
	local x, y = getCursorPosition()
	dxDrawImage(g_screenX * x - 2, g_screenY * y - 1, 15, 15, "client/images/cursor.png", 0, 0, 0, colors[state], true)
end

local function distanceLabel(x, y, z)
	local cx, cy, cz = getCameraMatrix()
	return string.format("%.3f m", math.sqrt((x - cx)^2 + (y - cy)^2 + (z - cz)^2))
end

local function drawLine(x, y, text, height, shadow, color)
	local halfWidth = dxGetTextWidth(text, INFO_SCALE, INFO_FONT) / 2
	dxDrawText(text, x - halfWidth + 1, y + 1, x + halfWidth, y + height, shadow, INFO_SCALE, INFO_FONT)
	dxDrawText(text, x - halfWidth, y, x + halfWidth, y + height, color, INFO_SCALE, INFO_FONT)
end

function createHighlighterText(x, y, title, kind, distance)
	local height = dxGetFontHeight(INFO_SCALE, INFO_FONT)
	drawLine(x, y - 48, title, height, -16777216, INFO_COLOR)
	drawLine(x, y - 32, kind, height, -1728053248, -1714894593)
	drawLine(x, y + 16, distance, height, -16777216, INFO_COLOR)
	return true
end

addEventHandler("onClientRender", root,
	function ()
		if editor.suspended or getElementData(resourceRoot,"g_in_test") then
			return
		end
		--
		local camX, camY, camZ, endX, endY, endZ = getCameraLine()
		local labelCenterX,labelCenterY,crosshairState
		if editor.mode == editor.CAMERA_MODE then
			crosshairState = setCrosshairState
			labelCenterX,labelCenterY = g_screenX/2, g_screenY/2
		else
			if editor_gui.guiGetMouseOverElement() then return end
			labelCenterX,labelCenterY, endX,endY,endZ = getCursorPosition()
			if not labelCenterX or labelCenterX == 0 or labelCenterX == 1 or labelCenterY == 0 or labelCenterY == 1 then
				return
			end
			labelCenterX = labelCenterX * g_screenX
			labelCenterY = labelCenterY * g_screenY
			crosshairState = setCursorCrosshairState
		end
		if not g_mouseOver or isMTAWindowActive() or guiGetInputEnabled() then
			if g_targetedElement then
				g_targetedPart = nil
				g_targetedElement = nil
				setCrosshairState(CROSSHAIR_NOTHING)
			end
			return
		end
		if editor.dragElement and not editor.selectedElement then
			local camX2, camY2, camZ2, lookX, lookY, lookZ = getCameraMatrix()
			local distance = math.sqrt((editor.dragPosition.x - lookX)^2 +
									   (editor.dragPosition.y - lookY)^2 +
				 (editor.dragPosition.z and (editor.dragPosition.z - lookZ)^2 or 0))

			if distance > DRAG_CAMERA_MINIMAL_DISTANCE then
				selectElement(editor.dragElement, editor.MOUSE_SUBMODE)
			end
			return
		end

		local targetElement, targetX, targetY, targetZ, buildingInfo = getTargetedElement()
		if targetElement and not editor.selectWorldBuilding then
			if targetElement ~= g_targetedPart then
				g_targetedPart = targetElement
				g_targetedElement = edf.edfGetAncestor(targetElement)
			end

			createHighlighterText(labelCenterX, labelCenterY, getElementID(g_targetedElement) or "",
				"["..getElementType(g_targetedElement).."]", distanceLabel(targetX, targetY, targetZ))
		else
			g_targetedPart, g_targetedElement = nil, nil
		end

		editor.worldBuildingInfo = nil
		if editor.selectWorldBuilding then
			local title = editor.removeWorldBuilding and "[REMOVE WORLD OBJECT]" or "[SELECT WORLD OBJECT]"
			if not targetElement and buildingInfo then
				title = buildingInfo.id.." ("..tostring(engineGetModelNameFromID(buildingInfo.id))..")"
				if buildingInfo.LODid ~= nil then title = title.." LOD: "..buildingInfo.LODid end
				editor.worldBuildingInfo = buildingInfo
				createHighlighterText(labelCenterX, labelCenterY, title, "[world]", distanceLabel(targetX, targetY, targetZ))
			else
				createHighlighterText(labelCenterX, labelCenterY, title, "", "")
			end
		end

		if editor.sensitivityMode then
			crosshairState(CROSSHAIR_SENSITIVE)
			return
		end

		if targetElement and not editor.selectedElement then
			crosshairState(CROSSHAIR_MOUSEOVER)
		else
			local waterCollision, wCX, wCY, wCZ = testLineAgainstWater(camX, camY, camZ, endX, endY, endZ)
			local groundCollision, gCX, gCY, gCZ =
				processLineOfSight(camX, camY, camZ, endX, endY, endZ, true, true, true, true, true, true, false, true, localPlayer)

			if waterCollision and (not groundCollision or
				getDistanceBetweenPoints3D(wCX, wCY, wCZ, camX, camY, camZ) <= getDistanceBetweenPoints3D(gCX, gCY, gCZ, camX, camY, camZ)) then
				crosshairState(CROSSHAIR_WATER)
			else
				crosshairState(groundCollision and CROSSHAIR_WORLD or CROSSHAIR_NOTHING)
			end
		end
	end
)

function createCrosshair()
	setCrosshairState(CROSSHAIR_NOTHING)
end

function showCrosshair(status)
	g_showCrosshair = status
	return true
end

function enableMouseOver(enabled)
	g_mouseOver = enabled
end
