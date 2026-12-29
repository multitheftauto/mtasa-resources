local attachPlayersEnabled = false
local disabledCollisions = {}
local previousAlpha


function getCameraRotation ()
	local px, py, pz, lx, ly, lz = getCameraMatrix()
	local rotz = 6.2831853071796 - math.atan2 ( ( lx - px ), ( ly - py ) ) % 6.2831853071796
	local rotx = math.atan2 ( lz - pz, getDistanceBetweenPoints2D ( lx, ly, px, py ) )
	--Convert to degrees
	rotx = math.deg(rotx)
	rotz = math.deg(rotz)

	return rotx, 180, rotz
end

local function attachRender()
	--Attach the local player
	local camX,camY,camZ = getCameraMatrix()
	setElementPosition ( localPlayer, camX,camY,camZ )
	if #getElementsByType"player" > 1 and freecam and freecam.getFreecamVelocity then
		local velocityX, velocityY, velocityZ = freecam.getFreecamVelocity()
		if velocityX and velocityY and velocityZ then
			setElementVelocity ( localPlayer, velocityX,velocityY,velocityZ )
		end
	else
		setElementVelocity(localPlayer, 0,0,0)
	end
	local x,y,z = getCameraRotation()
	setElementRotation(localPlayer, 0, 0, (-z)%360, "default", true)
	setElementRotation ( localPlayer, (-x),0,(-z)%360 )
	setElementCollisionsEnabled(localPlayer,true)
	setElementCollisionsEnabled(localPlayer,false)
end

local function attachPlayer(player)
	if getElementCollisionsEnabled(player) then
		setElementCollisionsEnabled(player, false)
		disabledCollisions[player] = true
	end
	if player == localPlayer then setElementAlpha(player, 0) end
end

function attachPlayers(enabled)
	if attachPlayersEnabled == enabled then return false end
	attachPlayersEnabled = enabled
	if enabled then
		previousAlpha = getElementAlpha(localPlayer)
		for _, player in ipairs(getElementsByType("player")) do attachPlayer(player) end
		return addEventHandler("onClientRender", root, attachRender)
	end
	for player in pairs(disabledCollisions) do
		if isElement(player) then setElementCollisionsEnabled(player, true) end
	end
	disabledCollisions = {}
	setElementAlpha(localPlayer, previousAlpha)
	setElementVelocity(localPlayer, 0, 0, 0)
	return removeEventHandler("onClientRender", root, attachRender)
end

addEventHandler("onClientPlayerSpawn", root, function()
	if attachPlayersEnabled then attachPlayer(source) end
end)

addEventHandler("onClientPlayerQuit", root, function()
	disabledCollisions[source] = nil
end)
