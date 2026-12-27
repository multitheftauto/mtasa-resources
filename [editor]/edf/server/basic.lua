-- basic element create functions table (cdata holds creation parameters)
EDFServer.constructors = {
	object = function(cdata)
		local object = createObject(cdata.model, cdata.position[1], cdata.position[2], cdata.position[3], cdata.rotation[1], cdata.rotation[2], cdata.rotation[3])
		setObjectScale(object, cdata.scale)
		return object
	end,
	vehicle = function(cdata)
		local vehicle = createVehicle(cdata.model, cdata.position[1], cdata.position[2], cdata.position[3], cdata.rotation[1], cdata.rotation[2], cdata.rotation[3], cdata.plate)
		if (getElementType(vehicle) == "vehicle" and getVehicleType(vehicle) == "Train") then
			setTrainDerailed(vehicle, true)
			setElementPosition(vehicle, cdata.position[1], cdata.position[2], cdata.position[3])
			setElementRotation(vehicle, cdata.rotation[1], cdata.rotation[2], cdata.rotation[3])
		end
		if cdata.color then
			setVehicleColor ( vehicle, unpack(cdata.color) )
		end
		if cdata.upgrades then
			for i, upgrade in ipairs(cdata.upgrades) do
				addVehicleUpgrade(vehicle, upgrade)
			end
		end
		return vehicle
	end,
	marker = function(cdata)
		local r,g,b,a = getColorFromString(cdata.color)
		if r then cdata.colorR = r; cdata.colorG = g; cdata.colorB = b; cdata.colorA = a end
		local marker = createMarker(cdata.position[1], cdata.position[2], cdata.position[3], cdata.type, cdata.size, cdata.colorR, cdata.colorG, cdata.colorB, cdata.colorA)
		if marker then
			if cdata.targetcolor then
				setElementData(marker, "targetcolor", cdata.targetcolor)
			end
			if cdata.targetsize then
				setElementData(marker, "targetsize", cdata.targetsize)
			end
			if cdata.target and cdata.target ~= "" then
				setElementData(marker, "target", cdata.target)
				edfSetMarkerTarget(marker, cdata.target)
			end
			edfApplyMarkerTargetArrowProperties(marker, cdata.targetcolor, cdata.targetsize)
		end
		return marker
	end,
	pickup = function(cdata)
		local pType, pAmount, pAmmo
		if cdata.type == "health" then
			pType = 0
			pAmount = cdata.amount
		elseif cdata.type == "armor" then
			pType = 1
			pAmount = cdata.amount
		else
			pType = 2
			pAmount = tonumber(cdata.type)
			pAmmo = cdata.amount
		end

		local pickup
		if pAmmo then
			pickup = createPickup(cdata.position[1], cdata.position[2], cdata.position[3], pType, pAmount, cdata.respawn, pAmmo)
		else
			pickup = createPickup(cdata.position[1], cdata.position[2], cdata.position[3], pType, pAmount, cdata.respawn)
		end

		--! workaround
		setElementData(pickup, "amount", pAmount)
		setElementData(pickup, "respawn", cdata.respawn)

		return pickup
	end,
	blip = function(cdata)
		local r,g,b,a = getColorFromString(cdata.color)
		if r then cdata.colorR = r; cdata.colorG = g; cdata.colorB = b; cdata.colorA = a end
		return createBlip(cdata.position[1], cdata.position[2], cdata.position[3], cdata.icon, cdata.size, cdata.colorR, cdata.colorG, cdata.colorB, cdata.colorA)
	end,
	radararea = function(cdata)
		local r,g,b,a = getColorFromString(cdata.color)
		if r then cdata.colorR = r; cdata.colorG = g; cdata.colorB = b; cdata.colorA = a end
		return createRadarArea(cdata.posX, cdata.posY, cdata.sizeX, cdata.sizeY, cdata.colorR, cdata.colorG, cdata.colorB, cdata.colorA)
	end,
	colshape = function(cdata)
		if cdata.type == "sphere" or cdata.type == "colsphere" then
			return createColSphere(cdata.position[1], cdata.position[2], cdata.position[3], cdata.radius)
		elseif cdata.type == "tube" or cdata.type == "coltube" then
			return createColTube(cdata.position[1], cdata.position[2], cdata.position[3], cdata.radius, cdata.height)
		elseif cdata.type == "rectangle" or cdata.type == "colrectangle" then
			return createColRectangle(cdata.position[1], cdata.position[2], cdata.position[3], cdata.width, cdata.depth)
		elseif cdata.type == "cube" or cdata.type == "cuboid" or cdata.type == "colcube" or cdata.type == "colcuboid" then
			return createColCuboid(cdata.position[1], cdata.position[2], cdata.position[3], cdata.width, cdata.depth, cdata.height)
		end
	end,
	ped = function(cdata)
		local ped = createPed ( cdata.model, cdata.position[1], cdata.position[2], cdata.position[3] )
		setElementRotation ( ped, 0, 0, (cdata.rotZ or 0) )
		return ped
	end,
	water = function(cdata)
		return createWater (
			cdata.position[1] - cdata.sizeX/2, cdata.position[2] - cdata.sizeY/2, cdata.position[3],
			cdata.position[1] + cdata.sizeX/2, cdata.position[2] - cdata.sizeY/2, cdata.position[3],
			cdata.position[1] - cdata.sizeX/2, cdata.position[2] + cdata.sizeY/2, cdata.position[3],
			cdata.position[1] + cdata.sizeX/2, cdata.position[2] + cdata.sizeY/2, cdata.position[3]
		)
	end,
}
