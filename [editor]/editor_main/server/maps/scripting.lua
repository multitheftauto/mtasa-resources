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
-- VERSION: RemoveWorldObjects (v1) AutoLOD (v5) MarkerTarget (v2) DeleteElementData (v1)

local usedLODModels = {}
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

    local out = header .. body .. footer

    local fh = fileCreate(outPath)
    if not fh then return false end
    local written = fileWrite(fh, out)
    return fileClose(fh) and written == #out
end
