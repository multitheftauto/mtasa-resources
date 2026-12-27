local mapState = EditorState.map

local function collectUsedObjectModels()
    local used = {}
    for _, obj in ipairs(getElementsByType("object", mapState.container)) do
        used[getElementModel(obj)] = true
    end
    return used
end

-- Write a per-map server script with a LOD_MAP only using used objects
function MapIO.writeScriptingExtension(resource)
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
-- VERSION: RemoveWorldObjects (v1) AutoLOD (v4) MarkerTarget (v1) DeleteElementData (v1)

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
		local objectLODModel = getElementData(objectElement, "lodModel")
		local posX = getElementData(objectElement, "posX")
		local posY = getElementData(objectElement, "posY")
		local posZ = getElementData(objectElement, "posZ")
		local objectInterior = getElementData(objectElement, "interior") or 0
		local objectRadius = getElementData(objectElement, "radius")

		if startEvent then
			-- Keep the restore arguments after clearing the map data.
			if removedModels then
				table.insert(removedModels, {objectModel, objectRadius, posX, posY, posZ, objectInterior})
				table.insert(removedModels, {objectLODModel, objectRadius, posX, posY, posZ, objectInterior})
			end
			removeWorldModel(objectModel, objectRadius, posX, posY, posZ, objectInterior)
			removeWorldModel(objectLODModel, objectRadius, posX, posY, posZ, objectInterior)
		else
			restoreWorldModel(objectModel, objectRadius, posX, posY, posZ, objectInterior)
			restoreWorldModel(objectLODModel, objectRadius, posX, posY, posZ, objectInterior)
		end
	end

	if startEvent then
		for i, marker in ipairs(getElementsByType("marker", source)) do
			local target = getElementData(marker, "target")
			if target then
				local markerType = getMarkerType(marker)
				if markerType == "ring" or markerType == "checkpoint" then
					if type(target) == "string" then
						target = split(target, 44)
					end
					if type(target) == "table" then
						local x, y, z = tonumber(target[1]), tonumber(target[2]), tonumber(target[3])
						if x and y and z then
							setMarkerTarget(marker, x, y, z)
						end
					end
				end
			end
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

					setElementInterior(lodObject, objectInterior)
					setElementDimension(lodObject, objectDimension)

					setElementParent(lodObject, objectElement)
					setLowLODElement(objectElement, lodObject)

					usedLODModels[lodModel] = true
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
				local delay = tonumber(getElementData(objectElement, "moveDelay")) or 0
				local time = getDistanceBetweenPoints3D(x,y,z,x + offsetX,y + offsetY,z + offsetZ) / speed * 1000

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

    local outPath = ":" .. getResourceName(resource) .. "/mapEditorScriptingExtension_s.lua"
    if fileExists(outPath) then
		fileDelete(outPath)
	end
    local fh = fileCreate(outPath)
    if not fh then
		return false
	end
    fileWrite(fh, out)
    fileClose(fh)
    return true
end
