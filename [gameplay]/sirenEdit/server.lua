local function validSirenTable(sirens)
	if type(sirens) ~= "table" or #sirens < 1 or #sirens > 8 then return false end
	local count = 0
	for index, siren in pairs(sirens) do
		if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #sirens then return false end
		if type(siren) ~= "table" then return false end
		for key, value in pairs(siren) do
			if type(value) ~= "number" or value ~= value or math.abs(value) >= math.huge then return false end
			if key ~= "x" and key ~= "y" and key ~= "z" then
				if key ~= "Red" and key ~= "Green" and key ~= "Blue" and key ~= "Alpha" and key ~= "Min_Alpha" then return false end
				if value < 0 or value > 255 then return false end
			end
		end
		count = count + 1
	end
	return count == #sirens
end

function siren_sync ( sirenTable )
	if not client or not validSirenTable(sirenTable) then return end
	local veh = source
	if getPedOccupiedVehicle(client) ~= veh then return end
	for k,v in ipairs( sirenTable ) do
		setVehicleSirens(veh, k, v.x ~= nil and v.x or 0, v.y ~= nil and v.y or 0, v.z ~= nil and v.z or 0, v.Red ~= nil and v.Red or 0, v.Green ~= nil and v.Green or 0, v.Blue ~= nil and v.Blue or 255, v.Alpha ~= nil and v.Alpha or 255, v.Min_Alpha ~= nil and v.Min_Alpha or 128)
	end
end
addEvent("sirens_sync", true)
addEventHandler("sirens_sync", root, siren_sync)

function siren_sync2 ( sirenTable )
	if not client or type(sirenTable) ~= "table" then return end
	local count, kind, flags = sirenTable.SirenCount, sirenTable.SirenType, sirenTable.Flags
	if type(count) ~= "number" or count % 1 ~= 0 or count < 1 or count > 8 then return end
	if type(kind) ~= "number" or kind % 1 ~= 0 or kind < 1 or kind > 4 then return end
	if type(flags) ~= "table" then return end
	for _, flag in pairs(flags) do
		if type(flag) ~= "boolean" then return end
	end
	local veh = source
	if getPedOccupiedVehicle(client) ~= veh then return end
	addVehicleSirens ( veh, sirenTable.SirenCount ~= nil and sirenTable.SirenCount or 1, sirenTable.SirenType ~= nil and sirenTable.SirenType or 2, sirenTable.Flags["360"] ~= nil and sirenTable.Flags["360"] or false, sirenTable.Flags.DoLOSCheck ~= nil and sirenTable.Flags.DoLOSCheck or false, sirenTable.Flags.UseRandomiser ~= nil and sirenTable.Flags.UseRandomiser or false, sirenTable.Flags.Silent ~= nil and sirenTable.Flags.Silent or false )
end
addEvent("sirens_sync2", true)
addEventHandler("sirens_sync2", root, siren_sync2)
