local mapState = EditorState.map

local function collectUsedObjectModels()
    local used = {}
    for _, obj in ipairs(getElementsByType("object", mapState.container)) do
        used[getElementModel(obj)] = true
    end
    return used
end

-- Write a per-map server script with a LOD_MAP only using used objects
function MapIO.writeScriptingExtension(outPath)
    local usedModels = collectUsedObjectModels()
    local pairsOut = {}
    for model in pairs(usedModels) do
        local lod = EditorState.lodModels[model]
        if lod then
            table.insert(pairsOut, string.format("[%d] = %d", model, lod))
        end
    end
    table.sort(pairsOut)

    local header = [[
-- FILE: mapEditorScriptingExtension_s.lua
-- PURPOSE: Prevent the map editor feature set being limited by what MTA can load from a map file by adding a script file to maps
-- VERSION: RemoveWorldObjects (v1) AutoLOD (v5) MarkerTarget (v2) DeleteElementData (v1) ColShapes (v3) Particles (v1) Sounds (v2) PedAnimations (v1) Lights (v1) Searchlights (v1) Textures (v1)

local usedLODModels = {}
local particles = {}
local playbackSettings = {}
local lights = {}
local searchlights = {}
local sounds = {}
local textures = {}
local LOD_MAP = {}
local removedModels

local function clearMapElementData(parent)
	for _, element in ipairs(getElementChildren(parent)) do
		for key in pairs(getAllElementData(element)) do
			removeElementData(element, key)
		end
		clearMapElementData(element)
	end
end

-- MTA loads custom XML tags as dummies. Replace each editor node before
-- map scripts use its ID and before optional element data cleanup.
local function createMapShape(node)
	local data = getAllElementData(node)
	local x, y, z = getElementPosition(node)
	local r, w, d, h = tonumber(data.radius), tonumber(data.width), tonumber(data.depth), tonumber(data.height)
	local shape
	if getElementType(node) == "editorColPolygon" then
		local offsets = split(tostring(data.points or ""), 44)
		if #offsets >= 6 and #offsets <= 512 and #offsets % 2 == 0 then
			local args = {x, y}
			for i = 1, #offsets, 2 do
				local dx, dy = tonumber(offsets[i]), tonumber(offsets[i + 1])
				if not dx or not dy then return end
				args[i + 2], args[i + 3] = x + dx, y + dy
			end
			shape = createColPolygon(unpack(args))
			local low, high = tonumber(data.minZ), tonumber(data.maxZ)
			if shape and (low or high) then
				setColPolygonHeight(shape, low or false, high or false)
			end
		end
	elseif data.type == "Sphere" and r and r > 0 then
		shape = createColSphere(x, y, z, r)
	elseif data.type == "Circle" and r and r > 0 then
		shape = createColCircle(x, y, r)
	elseif data.type == "Tube" and r and r > 0 and h and h > 0 then
		shape = createColTube(x, y, z, r, h)
	elseif w and w > 0 and d and d > 0 then
		if data.type == "Rectangle" then
			shape = createColRectangle(x - w / 2, y - d / 2, w, d)
		elseif data.type == "Cuboid" and h and h > 0 then
			shape = createColCuboid(x - w / 2, y - d / 2, z, w, d, h)
		end
	end
	local id = getElementID(node)
	if not shape then
		outputDebugString("Invalid collision shape: " .. tostring(id), 2)
		return
	end
	setElementParent(shape, getElementParent(node))
	setElementDimension(shape, tonumber(data.dimension) or getElementDimension(node))
	data.interior = nil
	for key, value in pairs(data) do setElementData(shape, key, value) end
	for _, child in ipairs(getElementChildren(node)) do setElementParent(child, shape) end
	destroyElement(node)
	if id and id ~= "" then setElementID(shape, id) end
end

addEventHandler("onResourceStart", resourceRoot, function()
	for _, kind in ipairs({"editorColShape", "editorColPolygon"}) do
		for _, node in ipairs(getElementsByType(kind, resourceRoot)) do createMapShape(node) end
	end
end, false, "high")

local function applyMarkerTarget(marker)
	local target = getElementData(marker, "target")
	if not target or target == "" then return end
	local kind = getMarkerType(marker)
	if kind ~= "ring" and kind ~= "checkpoint" then return end
	if type(target) == "string" then target = split(target, 44) end
	if type(target) ~= "table" then return end
	local x, y, z = tonumber(target[1]), tonumber(target[2]), tonumber(target[3])
	if not x or not y or not z or not setMarkerTarget(marker, x, y, z) then return end
	if kind ~= "checkpoint" or not setMarkerTargetArrowProperties then return end

	local color = getElementData(marker, "targetcolor")
	local size = tonumber(getElementData(marker, "targetsize"))
	if size and size < 0 then size = nil end
	if not color and not size then return end
	local r, g, b, a = getColorFromString(color or "#FF4040FF")
	if r then setMarkerTargetArrowProperties(marker, r, g, b, a, size) end
end

function onResourceStartOrStop(startedResource)
	local startEvent = eventName == "onResourceStart"
	if startEvent and get(getResourceName(startedResource)..".removeMapElementData") == true then
		removedModels = {}
	elseif not startEvent and removedModels then
		for _, model in ipairs(removedModels) do
			restoreWorldModel(unpack(model))
		end
		return
	end

	local removeObjects = getElementsByType("removeWorldObject", source)

	for removeID = 1, #removeObjects do
		local objectElement = removeObjects[removeID]
		local objectModel = getElementData(objectElement, "model")
		local objectLODModel = tonumber(getElementData(objectElement, "lodModel"))
		local posX = getElementData(objectElement, "posX")
		local posY = getElementData(objectElement, "posY")
		local posZ = getElementData(objectElement, "posZ")
		local objectInterior = getElementData(objectElement, "interior") or 0
		local objectRadius = getElementData(objectElement, "radius")

		local function update(model)
			if startEvent and removedModels then
				-- Keep the restore arguments after clearing the map data.
				table.insert(removedModels, {model, objectRadius, posX, posY, posZ, objectInterior})
			end
			local apply = startEvent and removeWorldModel or restoreWorldModel
			apply(model, objectRadius, posX, posY, posZ, objectInterior)
		end
		update(objectModel)
		if objectLODModel and objectLODModel > 0 and objectLODModel ~= tonumber(objectModel) then
			update(objectLODModel)
		end
	end

	if startEvent then
		for _, ped in ipairs(getElementsByType("ped", source)) do
			playbackSettings[ped] = PedAnimations.apply(ped)
		end
		for _, node in ipairs(getElementsByType("editorSearchLight", source)) do
			local data = getAllElementData(node)
			setElementDimension(node, tonumber(data.dimension) or getElementDimension(node))
			setElementInterior(node, tonumber(data.interior) or getElementInterior(node))
			searchlights[node] = {
				length = data.length, startRadius = data.startRadius, endRadius = data.endRadius,
				color = data.color, renderSpot = data.renderSpot, rotX = data.rotX, rotY = data.rotY, rotZ = data.rotZ,
			}
		end
		for _, node in ipairs(getElementsByType("editorLight", source)) do
			local data = getAllElementData(node)
			setElementDimension(node, tonumber(data.dimension) or getElementDimension(node))
			setElementInterior(node, tonumber(data.interior) or getElementInterior(node))
			lights[node] = {
				lightType = data.lightType, color = data.color, radius = data.radius,
				rotX = data.rotX, rotY = data.rotY, rotZ = data.rotZ,
			}
		end
		for _, node in ipairs(getElementsByType("editorSound", source)) do
			local data = getAllElementData(node)
			setElementDimension(node, tonumber(data.dimension) or getElementDimension(node))
			setElementInterior(node, tonumber(data.interior) or getElementInterior(node))
			sounds[node] = {
				url = data.url, container = data.container, bankId = data.bankId, soundId = data.soundId,
				looped = data.looped, volume = data.volume, speed = data.speed, maxDistance = data.maxDistance,
			}
		end
		-- Keep the effect settings for late joiners even when map data is cleared.
		for _, node in ipairs(getElementsByType("editorEffect", source)) do
			local data = getAllElementData(node)
			setElementDimension(node, tonumber(data.dimension) or getElementDimension(node))
			setElementInterior(node, tonumber(data.interior) or getElementInterior(node))
			particles[node] = {
				effect = data.effect, density = data.density, speed = data.speed,
				rotX = data.rotX, rotY = data.rotY, rotZ = data.rotZ, drawDistance = data.drawDistance,
			}
		end
		for _, marker in ipairs(getElementsByType("marker", source)) do
			applyMarkerTarget(marker)
		end

		local resourceName = getResourceName(startedResource)
		local useLODs = get(resourceName..".useLODs")
		local objectsTable = getElementsByType("object", source)
		if useLODs then

			for objectID = 1, #objectsTable do
				local objectElement = objectsTable[objectID]
				local objectModel = getElementModel(objectElement)
				local lodModel = LOD_MAP[objectModel]

				if lodModel then
					local objectX, objectY, objectZ = getElementPosition(objectElement)
					local objectRX, objectRY, objectRZ = getElementRotation(objectElement)
					local objectInterior = getElementInterior(objectElement)
					local objectDimension = getElementDimension(objectElement)
					local lodObject = createObject(lodModel, objectX, objectY, objectZ, objectRX, objectRY, objectRZ, true)

					if lodObject then
						setElementInterior(lodObject, objectInterior)
						setElementDimension(lodObject, objectDimension)
						setObjectScale(lodObject, getObjectScale(objectElement))
						setElementAlpha(lodObject, getElementAlpha(objectElement))
						setElementDoubleSided(lodObject, isElementDoubleSided(objectElement))
						if setElementParent(lodObject, objectElement) and setLowLODElement(objectElement, lodObject) then
							usedLODModels[lodModel] = true
						else
							destroyElement(lodObject)
						end
					end
				end
			end
		end

		for i = 1, #objectsTable do
			local objectElement = objectsTable[i]
			local x, y, z = getElementPosition(objectElement)
			local replacements = getElementData(objectElement, "textureReplacements", false)
			if replacements and replacements ~= "-" then textures[objectElement] = replacements end
			local offsetX = tonumber(getElementData(objectElement, "moveX"))
			local offsetY = tonumber(getElementData(objectElement, "moveY"))
			local offsetZ = tonumber(getElementData(objectElement, "moveZ"))
			if (offsetX and math.abs(offsetX) > 0) or (offsetY and math.abs(offsetY) > 0) or (offsetZ and math.abs(offsetZ) > 0) then
				if not offsetX then offsetX = 0 end
				if not offsetY then offsetY = 0 end
				if not offsetZ then offsetZ = 0 end

				local speed = tonumber(getElementData(objectElement, "moveSpeed")) or 1
				if speed <= 0 then speed = 1 end
				local delay = math.max(0, tonumber(getElementData(objectElement, "moveDelay")) or 0)
				local time = math.max(1, getDistanceBetweenPoints3D(x,y,z,x + offsetX,y + offsetY,z + offsetZ) / speed * 1000)

				local currentPosX, currentPosY, currentPosZ = getElementPosition(objectElement)
				local endPosX = currentPosX + offsetX
				local endPosY = currentPosY + offsetY
				local endPosZ = currentPosZ + offsetZ
				local properties = {
					moveTime = time,
					delay = delay,
					initialPosX = currentPosX,
					initialPosY = currentPosY,
					initialPosZ = currentPosZ,
					endPosX = endPosX,
					endPosY = endPosY,
					endPosZ = endPosZ,
				}
				if delay > 0 then
					setTimer(onObjectReachedInitialPosition, delay, 1, objectElement, properties)
				else
					onObjectReachedInitialPosition(objectElement, properties)
				end
			end
		end

		if removedModels then
			local dynamicRoot = getResourceDynamicElementRoot(startedResource)
			for _, map in ipairs(getElementChildren(resourceRoot, "map")) do
				if map ~= dynamicRoot then
					clearMapElementData(map)
				end
			end
		end
	end
end
addEventHandler("onResourceStart", resourceRoot, onResourceStartOrStop)
addEventHandler("onResourceStop", resourceRoot, onResourceStartOrStop)

function onObjectReachedEndPosition(objectElement, properties)
	if not isElement(objectElement) then return end
	stopObject(objectElement)
	local time = properties.moveTime
	local delay = properties.delay
	local initialPosX = properties.initialPosX
	local initialPosY = properties.initialPosY
	local initialPosZ = properties.initialPosZ
	moveObject(objectElement, time, initialPosX, initialPosY, initialPosZ)
	setTimer(onObjectReachedInitialPosition, time + delay, 1, objectElement, properties)
end

function onObjectReachedInitialPosition(objectElement, properties)
	if not isElement(objectElement) then return end
	stopObject(objectElement)
	local time = properties.moveTime
	if not time then return end
	local delay = properties.delay
	local endPosX = properties.endPosX
	local endPosY = properties.endPosY
	local endPosZ = properties.endPosZ
	moveObject(objectElement, time, endPosX, endPosY, endPosZ)
	setTimer(onObjectReachedEndPosition, time + delay, 1, objectElement, properties)
end

local function onPlayerResourceStart(resourceElement)
	local mapResource = resourceElement == resource

	if not mapResource then
		return
	end

	triggerClientEvent(source, "setLODsClient", resourceRoot, usedLODModels)
	if next(playbackSettings) then triggerClientEvent(source, "mapEditorPedPlayback", resourceRoot, playbackSettings) end
	if next(textures) then triggerClientEvent(source, "mapEditorTextures", resourceRoot, textures) end
	if next(sounds) then triggerClientEvent(source, "mapEditorSounds", resourceRoot, sounds) end
	if next(searchlights) then triggerClientEvent(source, "mapEditorSearchLights", resourceRoot, searchlights) end
	if next(lights) then triggerClientEvent(source, "mapEditorLights", resourceRoot, lights) end
	if next(particles) then triggerClientEvent(source, "mapEditorParticles", resourceRoot, particles) end
end
addEventHandler("onPlayerResourceStart", root, onPlayerResourceStart)

-- MTA LOD Table [object] = [lodmodel] trimmed to only include objects used in map

LOD_MAP = {
]]

    local footer = "\n}\n"

    local body
    if #pairsOut > 0 then
        body = "    " .. table.concat(pairsOut, ", ") .. "\n"
    else
        -- No LOD-able models used – keep table empty but valid
        body = ""
    end

    local animationFile = fileOpen("server/elements/pedanimations.lua", true)
    if not animationFile then return false end
    local playback = fileRead(animationFile, fileGetSize(animationFile))
    fileClose(animationFile)
    if not playback then return false end
    local out = "local PedAnimations\n" .. playback .. "\n" .. header .. body .. footer

    local fh = fileCreate(outPath)
    if not fh then return false end
    local written = fileWrite(fh, out)
    return fileClose(fh) and written == #out
end
