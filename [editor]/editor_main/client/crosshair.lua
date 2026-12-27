local editor = EditorState

local g_screenX, g_screenY = guiGetScreenSize ()

local g_targetedElement
local g_targetedPart

local CROSSHAIR_NOTHING = 1
local CROSSHAIR_WORLD = 2
local CROSSHAIR_WATER = 3
local CROSSHAIR_MOUSEOVER = 4
local CROSSHAIR_SENSITIVE = 5
local g_showLabels = true
local g_showCrosshair = true

local g_mouseOver = true

local DISTANCE_DECIMAL_PLACES = 3
local INFO_COLOR = -3618561
local INFO_SCALE,INFO_FONT = 1,"default"

local DRAG_CAMERA_MINIMAL_DISTANCE = 2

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

			local camX2, camY2, camZ2 = getCameraMatrix()
			local distance = math.sqrt( (targetX - camX2)^2 + (targetY - camY2)^2 + (targetZ - camZ2)^2 )
			local roundedDistance = string.format("%." .. (DISTANCE_DECIMAL_PLACES) .. "f", distance)
			createHighlighterText ( labelCenterX,labelCenterY,
							getElementID(g_targetedElement) or "",
							"["..getElementType(g_targetedElement).."]",
							roundedDistance .. " m"
			)
		else
			if g_targetedElement then
				g_targetedPart = nil
				g_targetedElement = nil
			end
		end

        -- HUD when selecting a world building
		editor.worldBuildingInfo = nil
        if editor.selectWorldBuilding then
            local line1 = ( not editor.removeWorldBuilding and "[SELECT WORLD OBJECT]" or "[REMOVE WORLD OBJECT]" )
            local line2 = ""
            local line3 = ""
			if not targetElement and buildingInfo then
				local camX2, camY2, camZ2 = getCameraMatrix()
				local distance = math.sqrt( (targetX - camX2)^2 + (targetY - camY2)^2 + (targetZ - camZ2)^2 )
				local roundedDistance = string.format("%." .. (DISTANCE_DECIMAL_PLACES) .. "f", distance)
				local modelName = tostring( engineGetModelNameFromID( buildingInfo.id ) )
				if ( buildingInfo.LODid ~= nil ) then
					line1 = buildingInfo.id .. " (" .. modelName .. ")" .. " LOD: " .. buildingInfo.LODid
				else
					line1 = buildingInfo.id .. " (" .. modelName .. ")"
				end
				line2 = "[world]"
				line3 = roundedDistance .. " m"
				editor.worldBuildingInfo = buildingInfo
			end
			createHighlighterText ( labelCenterX,labelCenterY, line1, line2, line3 )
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

			if waterCollision and groundCollision then
				if getDistanceBetweenPoints3D(wCX, wCY, wCZ, camX, camY, camZ) <= getDistanceBetweenPoints3D(gCX, gCY, gCZ, camX, camY, camZ) then
					crosshairState(CROSSHAIR_WATER)
				else
					crosshairState(CROSSHAIR_WORLD)
				end
			elseif waterCollision then
				crosshairState(CROSSHAIR_WATER)
			elseif groundCollision then
				crosshairState(CROSSHAIR_WORLD)
			else
				crosshairState(CROSSHAIR_NOTHING)
			end
		end
	end
)

function createCrosshair()
	g_showLabels = true
	setCrosshairState(CROSSHAIR_NOTHING)
end

function createHighlighterText ( absX,absY,text1,text2,text3 )
	if not g_showLabels then return false end
	local height = dxGetFontHeight ( INFO_SCALE, INFO_FONT )
	--
	local extent = dxGetTextWidth ( text1, INFO_SCALE, INFO_FONT )
	local xPos = absX - (extent/2)
	local yPos = absY - 48
	--First one is for the shadow
	dxDrawText ( text1, xPos + 1, yPos + 1, xPos + extent, yPos + height, -16777216, INFO_SCALE, INFO_FONT )
	dxDrawText ( text1, xPos, yPos, xPos + extent, yPos + height, INFO_COLOR, INFO_SCALE, INFO_FONT )
	--
	extent = dxGetTextWidth ( text2, INFO_SCALE, INFO_FONT )
	xPos = absX - (extent/2)
	yPos = absY - 32
	dxDrawText ( text2, xPos + 1, yPos + 1, xPos + extent, yPos + height, -1728053248, INFO_SCALE, INFO_FONT )
	dxDrawText ( text2, xPos, yPos, xPos + extent, yPos + height, -1714894593, INFO_SCALE, INFO_FONT )
	--
	extent = dxGetTextWidth ( text3, INFO_SCALE, INFO_FONT )
	xPos = absX - (extent/2)
	yPos = absY + 16
	dxDrawText ( text3, xPos + 1, yPos + 1, xPos + extent, yPos + height, -16777216, INFO_SCALE, INFO_FONT )
	dxDrawText ( text3, xPos, yPos, xPos + extent, yPos + height, INFO_COLOR, INFO_SCALE, INFO_FONT )
	return true
end

function setCrosshairState(state)
	if not g_showCrosshair then return end
	local color = tocolor(255,255,255,102)
	if state == CROSSHAIR_WORLD then
		color = tocolor(255,255,255,255)
	elseif state == CROSSHAIR_WATER then
		color = tocolor(80,203,227,255)
	elseif state == CROSSHAIR_MOUSEOVER then
		color = tocolor(191,203,134,255)
	elseif state == CROSSHAIR_SENSITIVE then
		color = tocolor(255,0,0,255)
	end
	dxDrawImage ( g_screenX/2 - 16, g_screenY/2 - 16, 32, 32, "client/images/crosshair.png",0,0,0,color,false)
end

function setCursorCrosshairState(state)
	local color
	if state == CROSSHAIR_NOTHING or state == CROSSHAIR_WORLD then
		return
	elseif state == CROSSHAIR_WATER then
		color = tocolor(80,203,227,255)
	elseif state == CROSSHAIR_MOUSEOVER then
		color = tocolor(191,203,134,255)
	elseif state == CROSSHAIR_SENSITIVE then
		color = tocolor(255,0,0,255)
	end
	local x,y = getCursorPosition()
	dxDrawImage ( g_screenX*x - 2, g_screenY*y - 1, 15, 15,  "client/images/cursor.png", 0,0,0,color,true )
end

function showCrosshair(status,labelStatus)
	g_showCrosshair = status
	-- g_showLabels = labelStatus
	return true
end

function enableMouseOver ( bool )
	g_mouseOver = bool
	return
end
