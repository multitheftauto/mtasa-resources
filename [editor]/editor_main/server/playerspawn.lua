local blipContainer
local blips = {}

local function createPlayerBlip(player)
	if not blipContainer or isElement(blips[player]) then return end
	local r, g, b = getPlayerNametagColor(player)
	local blip = createBlipAttachedTo(player, 0, 2, r, g, b, 255)
	if not blip then return end
	setElementParent(blip, blipContainer)
	blips[player] = blip
end

local function removePlayerBlip(player)
	local blip = blips[player]
	blips[player] = nil
	if isElement(blip) then destroyElement(blip) end
end

local function prepareBlips()
	-- Keep player blips outside the map so they are never saved as map objects.
	blipContainer = createElement("blipContainer")
	setElementParent(blipContainer, root)
	for _, player in ipairs(getElementsByType("player")) do
		createPlayerBlip(player)
	end
end

addEventHandler("onPlayerSpawn", root, function() createPlayerBlip(source) end)
addEventHandler("onPlayerQuit", root, function() removePlayerBlip(source) end)

local disable = function() cancelEvent() end
local pickupsDisabled = false

addEventHandler ( "onResourceStart", resourceRoot,
	function()
		for i,player in ipairs(getElementsByType"player") do
			spawnPlayer ( player, 2483, -1666, 21, 0, 0, 0, getWorkingDimension() )
		end
		disablePickups(true)
		setTimer(prepareBlips, 1000, 1)
	end
)

addEventHandler ( "onPlayerJoin", root,
	function()
		if not EditorState.map.testPhase then
			spawnPlayer ( source, 2483, -1666, 21, 0, 0, 0, getWorkingDimension() )
		end
	end
)

addEventHandler ( "onPlayerWasted", root,
	function()
		removePlayerBlip(source)
		if not EditorState.map.testPhase then
			local x,y,z = getElementPosition(source)
			local rx,ry,rz = getElementRotation(source)
			spawnPlayer ( source, x, y, z, rz, 0, 0, getWorkingDimension() )
		end
	end
)

function disablePickups(bool)
	if bool and not pickupsDisabled then
		pickupsDisabled = true
		addEventHandler ( "onPickupHit", root, disable )
	else
		pickupsDisabled = false
		removeEventHandler ( "onPickupHit", root, disable )
	end
end
