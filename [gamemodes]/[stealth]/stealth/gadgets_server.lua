
--TRIGGERS THE CLOAKING CLIENT FUNCTIONS
addEvent ("cloaktheplayer", true )

function cloakstart(thisplayer)
	if client and (source ~= client or thisplayer ~= client) then return end
	setElementData ( thisplayer, "stealthmode", "on" )
	playSoundFrontEnd ( thisplayer, 34 )
	setElementAlpha ( thisplayer, 10 )
end

addEventHandler("cloaktheplayer",root,cloakstart)

--TRIGGERS THE UNCLOAKING CLIENT FUNCTIONS
addEvent ("uncloaktheplayer", true )

function cloakstop(thisplayer)
	if client and (source ~= client or thisplayer ~= client) then return end
	if (cloakoff) then
		killTimer (cloakoff)
		cloakoff= nil
	end
	setElementData ( thisplayer, "stealthmode", "off" )
	playSoundFrontEnd ( thisplayer, 35 )
	setElementAlpha ( thisplayer, 255 )
end
addEventHandler("uncloaktheplayer",root,cloakstop)


--GOGGLES

addEvent ("goggleswap", true )

function changegoggles(player)
	if client and (source ~= client or player ~= client) then return end
	local currentgoggles = getPedWeapon ( player, 11 )
	if currentgoggles == 44 then
		giveWeapon ( player, 45, 1 )
		outputChatBox("Infrared.",player, 255, 69, 0)
	elseif currentgoggles == 45 then
		giveWeapon ( player, 44, 1 )
		outputChatBox("Nightvision.",player, 255, 69, 0)
	end
end

addEventHandler("goggleswap",root,changegoggles)


--PROXY MINES

--LAYS THE MINE AND SETS THE COL

addEvent ("poopoutthemine", true )

local mineCollisions = {}
function laymine(player)
	if client and (source ~= client or player ~= client) then return end
	local posx, posy, posz = getElementPosition ( player )
	local landmine = createObject ( 1510, posx, posy, posz - .999, 0, 0, 3.18 )
	local landminecol = createColSphere ( posx, posy, posz, 3 )
	setElementData ( landminecol, "type", "alandmine" )
	setElementData ( landminecol, "owner", player )
	setElementData ( landmine, "type", "proximity" )
	setElementParent ( landmine, landminecol )
	mineCollisions[landmine] = landminecol
	addEventHandler("onElementDestroy", landmine, function()
		mineCollisions[source] = nil
	end, false)
end

addEventHandler("poopoutthemine",root,laymine)

--DETECTS THE HIT
function landminehit ( player, matchingDimension )
	if ( getElementData ( source, "type" ) == "alandmine" ) then
		if ( getElementData ( player, "stealthmode" ) ~= "on" ) then
			local mineowner = getElementData ( source, "owner" )
			local ownersteam = getPlayerTeam ( mineowner )
			local victimteam = getPlayerTeam ( player )
			if ownersteam ~= victimteam then --IS THIS PLAYER ON THE SAME TEAM AS THE GUY WHO PUT IT THERE?
				local posx, posy, posz = getElementPosition ( source )
				createExplosion (posx, posy, posz, 8, mineowner )
				setElementData ( source, "type", nil )
				destroyElement ( source )
			end
		end
	end
end

addEventHandler ( "onColShapeHit", root, landminehit )


--KILLS THE MINE WHEN SHOT

addEvent ("destroylandmine", true )

function destroymine(hitElement)
	if not client or source ~= client or not isElement(hitElement) then return end
	local collision = mineCollisions[hitElement]
	if isElement(collision) and getElementParent(hitElement) == collision then
		destroyElement(collision)
	end
end

addEventHandler("destroylandmine",root,destroymine)


--SPYCAMERA

addEvent ("placethecam", true )

function dropcamera(player)
	if client and (source ~= client or player ~= client) then return end
	local playerrot = select(3, getElementRotation(player))
	local rot = playerrot-180
	triggerClientEvent(player,"findcamerapos",root,rot )
end

addEventHandler("placethecam",root,dropcamera)


addEvent ("cameraobject", true )

function placecamball(x, y, z)
	if not client or source ~= client then return end
	if type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then return end
	local player = client
	local px, py, pz = getElementPosition(player)
	-- The client places the camera one unit away. Allow for movement during transit.
	local distanceSquared = (px - x)^2 + (py - y)^2 + (pz - z)^2
	if distanceSquared ~= distanceSquared or distanceSquared > 25 then return end
	local camball = createObject ( 3106, x, y, z )
	local camcol = createColSphere ( x, y, z, 1 )
	setElementData ( camcol, "camowner", player )
	setElementData ( camcol, "type", "acamera" )
	setElementParent ( camball, camcol )
end

addEventHandler("cameraobject",root,placecamball)

addEvent ("killcameraobject", true )

function removecamball(player)
	if client and (source ~= client or player ~= client) then return end
	coltable = getElementsByType ( "colshape" )
	for theKey,thecol in ipairs(coltable) do
		if getElementData ( thecol, "camowner" ) == player then
			setElementData ( thecol, "type", nil )
			destroyElement ( thecol )
		end
	end
end

addEventHandler("killcameraobject",root,removecamball)


--SHIELD

addEvent ("shieldup", true )

function maketheshield (player)
	if client and (source ~= client or player ~= client) then return end
	local x, y, z = getElementPosition( player )
	shield = createObject ( 1631, x, y, z, 0, 0, 0 )
	setElementData ( shield, "type", "ashield" )
	if isPedDucked ( player ) then
		attachElements( shield, player, .2, .5, -.6, 0, 90, 0 )
	else
		giveWeapon ( player, 0, 0, true )
		attachElements( shield, player, .2, .5, .2 )
	end
end

addEventHandler("shieldup", root , maketheshield)


addEvent ("shielddown", true )

function killtheshield (player, currentweapon )
	if client and (source ~= client or player ~= client) then return end
	if type(currentweapon) ~= "number" or currentweapon % 1 ~= 0 or currentweapon < 0 or currentweapon > 46 then return end
	for _, element in ipairs(getAttachedElements(player)) do
		if getElementType(element) == "object" and getElementModel(element) == 1631 and getElementData(element, "type") == "ashield" then
			destroyElement(element)
			local slot = getSlotFromWeapon(currentweapon)
			if slot and getPedWeapon(player, slot) == currentweapon then
				setPedWeaponSlot(player, slot)
			end
			return
		end
	end
end

addEventHandler("shielddown", root , killtheshield)
