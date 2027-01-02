addEventHandler ( "onPickupHit", root,
	function ( player )
		if ( not isPedInVehicle ( player ) ) then
			if ( getPickupType ( source ) == 2 ) then
				local p_weapon = getPickupWeapon ( source )
				local weapon = getPedWeapon ( player ) --Save some bandwidth if they have this weapon already
				local p_slot = getSlotFromWeapon ( p_weapon )
				if p_slot ~= 0 and p_slot ~= 12 and weapon ~= p_weapon then
					triggerClientEvent ( player, "ph_onClientPickupHit", source )
					cancelEvent ()
				end
			end
		end
	end
)

addEvent ( "ph_onPlayerPickupAccept", true )
addEventHandler ( "ph_onPlayerPickupAccept", root,
	function (sourcePickup)
		if client and client == source then
			if ( not isElement ( sourcePickup ) or getElementType ( sourcePickup ) ~= "pickup" ) then
				return
			end
			if ( getPickupType ( sourcePickup ) ~= 2 or isPedInVehicle ( client ) ) then
				return
			end
			if getElementDimension(client) ~= getElementDimension(sourcePickup) or getElementInterior(client) ~= getElementInterior(sourcePickup) then
				return
			end
			local x, y, z = getElementPosition ( client )
			local px, py, pz = getElementPosition ( sourcePickup )
			if ( getDistanceBetweenPoints3D ( x, y, z, px, py, pz ) > 5 ) then
				return
			end
			usePickup ( sourcePickup, client )
			playSoundFrontEnd ( client, 18 )
		end
	end
)
