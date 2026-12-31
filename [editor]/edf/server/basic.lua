-- basic element create functions table (cdata holds creation parameters)
EDFServer.constructors = {
	building = function(cdata)
		local x, y, z = unpack(cdata.position)
		if math.abs(x) > 3000 or math.abs(y) > 3000 then return false end
		local rx, ry, rz = unpack(cdata.rotation)
		local building = createBuilding(cdata.model, x, y, z, rx, ry, rz, cdata.interior)
		if building and cdata.collisions == "false" then setElementData(building, "collisions", "false") end
		return building
	end,
	object = function(cdata)
		local object = createObject(cdata.model, cdata.position[1], cdata.position[2], cdata.position[3], cdata.rotation[1], cdata.rotation[2], cdata.rotation[3])
		if object then
			local scale = cdata.scale or 1
			setObjectScale(object, cdata.scaleX or scale, cdata.scaleY or scale, cdata.scaleZ or scale)
		end
		return object
	end,
	vehicle = function(cdata)
		local vehicle = createVehicle(cdata.model, cdata.position[1], cdata.position[2], cdata.position[3], cdata.rotation[1], cdata.rotation[2], cdata.rotation[3], cdata.plate)
		if not vehicle then return false end
		if getVehicleType(vehicle) == "Train" then
			setTrainDerailed(vehicle, true)
			setElementPosition(vehicle, cdata.position[1], cdata.position[2], cdata.position[3])
			setElementRotation(vehicle, cdata.rotation[1], cdata.rotation[2], cdata.rotation[3])
		end
		if cdata.color then
			setVehicleColor ( vehicle, unpack(cdata.color) )
		end
		for slot = 1, 4 do
			local key = "color" .. slot
			if cdata[key] then EDFProperties.types.vehicle[key].set(vehicle, cdata[key]) end
		end
		if cdata.paintjob then setVehiclePaintjob(vehicle, cdata.paintjob) end
		if cdata.lightsOn then EDFProperties.types.vehicle.lightsOn.set(vehicle, cdata.lightsOn) end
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
		local x, y, z = unpack(cdata.position)
		local kind = cdata.type == "health" and 0 or cdata.type == "armor" and 1 or 2
		local pickup
		if kind == 2 then
			pickup = createPickup(x, y, z, kind, tonumber(cdata.type), cdata.respawn, cdata.amount)
		else
			pickup = createPickup(x, y, z, kind, cdata.amount, cdata.respawn)
		end
		if not pickup then return false end
		setElementData(pickup, "amount", cdata.amount)
		setElementData(pickup, "respawn", cdata.respawn)
		return pickup
	end,
	blip = function(cdata)
		local r,g,b,a = getColorFromString(cdata.color)
		if r then cdata.colorR = r; cdata.colorG = g; cdata.colorB = b; cdata.colorA = a end
		return createBlip(cdata.position[1], cdata.position[2], cdata.position[3], cdata.icon, cdata.size,
			cdata.colorR, cdata.colorG, cdata.colorB, cdata.colorA, cdata.ordering or 0, cdata.visibleDistance or 16383)
	end,
	radararea = function(cdata)
		local r,g,b,a = getColorFromString(cdata.color)
		if r then cdata.colorR = r; cdata.colorG = g; cdata.colorB = b; cdata.colorA = a end
		return createRadarArea(cdata.posX, cdata.posY, cdata.sizeX, cdata.sizeY, cdata.colorR, cdata.colorG, cdata.colorB, cdata.colorA)
	end,
	colshape = function(cdata)
		local shape = EDFProperties.convert.colshapeType(cdata.type)
		local x, y, z = unpack(cdata.position)
		if shape == "colsphere" then
			return createColSphere(x, y, z, cdata.radius)
		elseif shape == "colcircle" then
			return createColCircle(x, y, cdata.radius)
		elseif shape == "coltube" then
			return createColTube(x, y, z, cdata.radius, cdata.height)
		elseif shape == "colrectangle" then
			return createColRectangle(x, y, cdata.width, cdata.depth)
		elseif shape == "colcube" then
			return createColCuboid(x, y, z, cdata.width, cdata.depth, cdata.height)
		end
	end,
	ped = function(cdata)
		local ped = createPed ( cdata.model, cdata.position[1], cdata.position[2], cdata.position[3] )
		if ped then setElementRotation(ped, 0, 0, cdata.rotZ or 0) end
		return ped
	end,
	water = function(cdata)
		local x, y, z = unpack(cdata.position)
		local w, d = tonumber(cdata.sizeX), tonumber(cdata.sizeY)
		if not w or not d or w < 2 or d < 2 or w > 5996 or d > 5996 or w % 2 ~= 0 or d % 2 ~= 0 then return false end
		local function edge(center, size)
			return math.max(-3000, math.min(3000 - size, 2 * math.floor((center - size / 2 + 1) / 2)))
		end
		local left, bottom = edge(x, w), edge(y, d)
		return createWater(left, bottom, z, left+w, bottom, z, left, bottom+d, z, left+w, bottom+d, z, cdata.shallow == true)
	end,
}
