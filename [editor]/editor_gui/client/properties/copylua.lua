local ui = GUIState.properties

local names = {
	object = "object", building = "building", vehicle = "vehicle", ped = "ped",
	marker = "marker", pickup = "pickup", blip = "blip", radararea = "area",
	editorColShape = "shape", editorColPolygon = "polygon", editorEffect = "effect", editorSound = "sound", editorLight = "light", editorSearchLight = "searchlight",
	water = "water", removeWorldObject = "removal",
}

function ui.canCopyLua(kind)
	return names[kind] ~= nil
end

-- Only function names and local variables come from the generator. Quote all map text.
local function arguments(...)
	local args = {}
	for i = 1, select("#", ...) do
		local value = select(i, ...)
		if type(value) == "string" then
			args[i] = string.format("%q", value)
		elseif type(value) == "boolean" then
			args[i] = tostring(value)
		else
			assert(type(value) == "number" and math.abs(value) < math.huge)
			args[i] = string.format("%.9g", value)
		end
	end
	return table.concat(args, ", ")
end

local function addMovement(lines, p)
	local x, y, z = unpack(p.position)
	local dx, dy, dz = p.moveX, p.moveY, p.moveZ
	if dx == 0 and dy == 0 and dz == 0 then return end
	local speed = p.moveSpeed > 0 and p.moveSpeed or 1
	local duration = math.max(1, math.floor(math.sqrt(dx*dx + dy*dy + dz*dz) * 1000 / speed))
	local delay = math.max(0, p.moveDelay)
	lines[#lines + 1] = string.format([[local function moveNext(forward)
	if not isElement(object) then return end
	if forward then
		moveObject(object, %s)
	else
		moveObject(object, %s)
	end
	setTimer(moveNext, %s, 1, not forward)
end]], arguments(duration, x + dx, y + dy, z + dz), arguments(duration, x, y, z), arguments(duration + delay))
	lines[#lines + 1] = delay > 0 and ("setTimer(moveNext, " .. arguments(delay) .. ", 1, true)") or "moveNext(true)"
end

local function generate(kind, element, p, id)
	local name = names[kind]
	local lines = {}
	local function create(fn, ...)
		lines[1] = "local " .. name .. " = " .. fn .. "(" .. arguments(...) .. ")"
	end
	local function set(fn, ...)
		lines[#lines + 1] = fn .. "(" .. name .. ", " .. arguments(...) .. ")"
	end
	local x, y, z = unpack(p.position or {})
	local rx, ry, rz = unpack(p.rotation or {})
	if p.model then assert(tonumber(p.model)) end

	if kind == "object" then
		create("createObject", p.model, x, y, z, rx, ry, rz)
		if p.scaleX ~= p.scaleY or p.scaleX ~= p.scaleZ then
			set("setObjectScale", p.scaleX, p.scaleY, p.scaleZ)
		elseif p.scaleX ~= 1 then
			set("setObjectScale", p.scaleX)
		end
		if p.doublesided == "true" then set("setElementDoubleSided", true) end
		if p.breakable == "false" then set("setObjectBreakable", false) end
	elseif kind == "building" then
		create("createBuilding", p.model, x, y, z, rx, ry, rz, p.interior)
	elseif kind == "vehicle" then
		create("createVehicle", p.model, x, y, z, rx, ry, rz, p.plate)
		local colors = {}
		for i = 1, 4 do
			local r, g, b = getColorFromString(p["color" .. i])
			colors[#colors + 1], colors[#colors + 2], colors[#colors + 3] = r, g, b
		end
		set("setVehicleColor", unpack(colors))
		if tonumber(p.paintjob) ~= 3 then set("setVehiclePaintjob", tonumber(p.paintjob)) end
		for _, upgrade in ipairs(p.upgrades) do set("addVehicleUpgrade", upgrade) end
		if p.lightsOn ~= "automatic" then set("setVehicleOverrideLights", p.lightsOn == "true" and 2 or 1) end
		if p.sirens == "true" then set("setVehicleSirensOn", true) end
		if p.locked == "true" then set("setVehicleLocked", true) end
		if p.landingGearDown == "false" then set("setVehicleLandingGearDown", false) end
	elseif kind == "ped" then
		create("createPed", p.model, x, y, z, p.rotZ)
		if p.armor > 0 then set("setPedArmor", p.armor) end
	elseif kind == "pickup" then
		if p.type == "health" or p.type == "armor" then
			create("createPickup", x, y, z, p.type == "health" and 0 or 1, p.amount, p.respawn)
		else
			create("createPickup", x, y, z, 2, tonumber(p.type), p.respawn, p.amount)
		end
	elseif kind == "blip" then
		local r, g, b, a = getColorFromString(p.color)
		create("createBlip", x, y, z, p.icon, p.size, r, g, b, a, p.ordering, p.visibleDistance)
	elseif kind == "radararea" then
		create("createRadarArea", p.posX, p.posY, p.sizeX, p.sizeY, getColorFromString(p.color))
	elseif kind == "marker" then
		create("createMarker", x, y, z, p.type, p.size, getColorFromString(p.color))
		if (p.type == "checkpoint" or p.type == "ring") and p.target ~= "" then
			local target = split(p.target, 44)
			set("setMarkerTarget", tonumber(target[1]), tonumber(target[2]), tonumber(target[3]))
			if p.type == "checkpoint" then
				local r, g, b, a = getColorFromString(p.targetcolor)
				if p.targetsize >= 0 then
					set("setMarkerTargetArrowProperties", r, g, b, a, p.targetsize)
				else
					set("setMarkerTargetArrowProperties", r, g, b, a)
				end
			end
		end
	elseif kind == "editorColShape" then
		if p.type == "Sphere" then create("createColSphere", x, y, z, p.radius)
		elseif p.type == "Circle" then create("createColCircle", x, y, p.radius)
		elseif p.type == "Tube" then create("createColTube", x, y, z, p.radius, p.height)
		elseif p.type == "Rectangle" then create("createColRectangle", x - p.width / 2, y - p.depth / 2, p.width, p.depth)
		else create("createColCuboid", x - p.width / 2, y - p.depth / 2, z, p.width, p.depth, p.height) end
	elseif kind == "editorColPolygon" then
		local points = split(getElementData(element, "points", false), 44)
		local args = {x, y}
		for i = 1, #points, 2 do
			args[i + 2], args[i + 3] = x + tonumber(points[i]), y + tonumber(points[i + 1])
		end
		create("createColPolygon", unpack(args))
		if p.minZ ~= "" or p.maxZ ~= "" then
			set("setColPolygonHeight", tonumber(p.minZ) or false, tonumber(p.maxZ) or false)
		end
	elseif kind == "water" then
		local vertices = {}
		for i = 1, 4 do
			local vx, vy, vz = getWaterVertexPosition(element, i)
			if not vx then break end
			local n = #vertices
			vertices[n + 1], vertices[n + 2], vertices[n + 3] = vx, vy, vz
		end
		vertices[#vertices + 1] = p.shallow
		create("createWater", unpack(vertices))
	elseif kind == "editorSound" then
		local path = ui.soundPath(p.url)
		if path ~= "" then
			create("playSound3D", path, x, y, z, p.looped == "true")
		else
			create("playSFX3D", p.container, p.bankId, p.soundId, x, y, z, p.looped == "true")
		end
		table.insert(lines, 1, "-- Client-side")
		lines[#lines + 1] = "if not sound then return end"
		set("setSoundVolume", p.volume)
		assert(ui.validSoundSpeed(p.speed))
		set("setSoundSpeed", p.speed)
		set("setSoundMaxDistance", p.maxDistance)
	elseif kind == "editorSearchLight" then
		local tx, ty, tz = editor_main.getEditorSearchLightEnd(x, y, z, rx, ry, rz, p.length)
		create("createSearchLight", x, y, z, tx, ty, tz, p.startRadius, p.endRadius, p.renderSpot == "true")
		table.insert(lines, 1, "-- Client-side")
		lines[#lines + 1] = "if not searchlight then return end"
		local r, g, b, a = getColorFromString(p.color)
		lines[#lines + 1] = "if setSearchLightColor then setSearchLightColor(searchlight, tocolor(" .. arguments(r, g, b, a or 255) .. ")) end"
	elseif kind == "editorLight" then
		create("createLight", editor_main.getEditorLightArguments(p.lightType, x, y, z, p.radius, p.color, rx, ry, rz))
		table.insert(lines, 1, "-- Client-side")
	elseif kind == "editorEffect" then
		create("createEffect", p.effect, x, y, z, rx, ry, rz, p.drawDistance, false)
		set("setEffectDensity", p.density)
		set("setEffectSpeed", p.speed)
		table.insert(lines, 1, "-- Client-side")
	elseif kind == "removeWorldObject" then
		local function remove(model)
			lines[#lines + 1] = "removeWorldModel(" .. arguments(model, p.radius, x, y, z, p.interior) .. ")"
		end
		remove(p.model)
		if p.lodModel > 0 and p.lodModel ~= p.model then remove(p.lodModel) end
		return table.concat(lines, "\n")
	end

	if id ~= "" then set("setElementID", id) end
	if p.interior and p.interior ~= 0 and kind ~= "building" then set("setElementInterior", p.interior) end
	if p.dimension and p.dimension ~= 0 then set("setElementDimension", p.dimension) end
	if p.alpha and p.alpha ~= 255 then set("setElementAlpha", p.alpha) end
	if p.health and p.health ~= (kind == "ped" and 100 or 1000) then set("setElementHealth", p.health) end
	if p.frozen == "true" then set("setElementFrozen", true) end
	if p.collisions == "false" then set("setElementCollisionsEnabled", false) end
	if kind == "object" then addMovement(lines, p) end
	if kind == "ped" and p.animName and p.animName ~= "" then
		local posed = p.animPose >= 0
		set("setPedAnimation", p.animBlock, p.animName, posed and -1 or p.animDuration,
			posed or p.animLoop == "true", not posed and p.animUpdatePosition == "true",
			not posed and p.animInterruptible == "true", posed or p.animFreezeLastFrame == "true", p.animBlend)
		if posed or p.animSpeed ~= 1 then set("setPedAnimationSpeed", p.animName, posed and 0 or p.animSpeed) end
		if posed then set("setPedAnimationProgress", p.animName, p.animPose) end
	end
	return table.concat(lines, "\n")
end

function ui.copyLua(button)
	if button ~= "left" or not ui.open or ui.bulk or not isElement(ui.element) then return end
	local values = {}
	for _, control in ipairs(ui.controls) do
		if control.validDirection and not control:validDirection() then
			outputMessage("Enter a non-zero spotlight direction.", 255, 128, 0)
			return false
		end
		if control.datafield and not control.scaleShortcut then
			local value = control:getValue()
			if value == nil or (control.name == "coord3d" and not ui.validCoordinates(value)) then
				return outputMessage("Check " .. control.label .. " before copying Lua.", 255, 128, 0)
			end
			values[control.datafield] = value
		end
	end
	ui.writeAnimation(values, nil, true)
	local id = guiGetText(ui.id)
	if getElementData(ui.element, "me:autoID", false) and id == getElementID(ui.element) then id = "" end
	local ok, code = pcall(generate, ui.elementType, ui.element, values, id)
	if not ok then return outputMessage("Check the element properties before copying Lua.", 255, 128, 0) end
	if not setClipboard(code) then return outputMessage("Could not copy Lua to the clipboard.", 255, 0, 0) end
	if ui.elementType == "object" then
		local textures = getElementData(ui.element, "textureReplacements", false)
		if ui.textureEdit or (textures and textures ~= "-" and textures ~= "") then
			return outputMessage("Lua copied without texture replacements. They require a client shader.", 255, 180, 0)
		end
	end
	outputMessage("Lua creation code copied to the clipboard.", 0, 255, 0)
end
