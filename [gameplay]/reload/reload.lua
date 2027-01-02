local function reloadWeapon()
	if not client or source ~= client then return false end
	if not isPedReloadingWeapon(client) then
		reloadPedWeapon(client)
	end
end
addEvent("relWep", true)
addEventHandler("relWep", root, reloadWeapon)