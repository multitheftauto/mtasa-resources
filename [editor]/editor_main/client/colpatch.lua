local PLACEMENT_FILENAME = "client/colpatch/placement.list"
local COL_FILENAME = "client/colpatch/patches.col"
local COL_LOAD_FRAME = 10 -- Files to load and replace per frame
local COL_CREATE_FRAME = 100 -- Objects to create per frame
local COL_RESTORE_FRAME = 20 -- Files to restore and destroy per frame
local COL_DESTROY_FRAME = 100 -- Objects to destroy per frame

local archive, placements
local collisions, objects, byModel -- objects maps live handles to placements, byModel includes hidden placements

function isColPatchObject(obj)
	return objects and objects[obj] or false
end

local function createPatch(p)
	local obj = createObject(p.id, p.x, p.y, p.z, p.rx, p.ry, p.rz)
	if not obj then return end
	setElementDimension(obj, getWorkingDimension())
	setElementAlpha(obj, 0)
	if p.int > 0 then setElementInterior(obj, p.int) end
	p.object = obj
	objects[obj] = p
end

local function destroyPatch(p)
	local obj = p.object
	p.object, objects[obj] = nil, nil
	destroyElement(obj)
end

-- Each placement stays hidden until its last overlapping removal is undone.
local hidden
local function updatePatches(element, restore)
	if restore then
		for p, removals in pairs(hidden) do
			if removals[element] then
				removals[element] = nil
				if not next(removals) then
					hidden[p] = nil
					createPatch(p)
				end
			end
		end
		return
	end
	if getElementDimension(element) ~= getWorkingDimension() then return end
	local model = tonumber(getElementData(element, "model"))
	local lod = tonumber(getElementData(element, "lodModel"))
	local interior = tonumber(getElementData(element, "interior")) or 0
	local x, y, z = getElementData(element, "posX"), getElementData(element, "posY"), getElementData(element, "posZ")
	local radius = tonumber(getElementData(element, "radius"))
	if not radius then return end
	local function hide(modelID)
		if not byModel[modelID] then return end
		for _, p in ipairs(byModel[modelID]) do
			if (interior == -1 or p.int == interior) and getDistanceBetweenPoints3D(p.x, p.y, p.z, x, y, z) <= radius then
				hidden[p] = hidden[p] or {}
				hidden[p][element] = true
				if p.object then destroyPatch(p) end
			end
		end
	end
	hide(model)
	if lod and lod > 0 and lod ~= model then hide(lod) end
end

local function onWorldObjectChange()
	if byModel and getElementType(source) == "removeWorldObject" then
		updatePatches(source, eventName ~= "onClientElementCreate")
	end
end
addEventHandler("onClientElementCreate", resourceRoot, onWorldObjectChange)
addEventHandler("onClientElementDestroyed", resourceRoot, onWorldObjectChange)
addEventHandler("onClientElementDestroy", resourceRoot, onWorldObjectChange)

function loadColPatchPlacements()
	local file = fileOpen(PLACEMENT_FILENAME, true)
	if not file then return false end

	placements = {}
	local fileStr = fileRead(file, fileGetSize(file))
	fileClose(file)

	for _, line in ipairs(split(fileStr, "\n")) do
		local v = split(line, ",")
		local pl = {
			id = tonumber(v[1]),
			int = tonumber(v[2]),
			x = tonumber(v[3]),
			y = tonumber(v[4]),
			z = tonumber(v[5]),
			rx = tonumber(v[6]),
			ry = tonumber(v[7]),
			rz = tonumber(v[8]),
		}
		if pl.id and pl.int and pl.x and pl.y and pl.z and pl.rx and pl.ry and pl.rz then
			pl.int = pl.int % 256 -- The upper bits contain placement flags.
			table.insert(placements, pl)
		end
	end

	return true
end

function loadColPatchArchive()
	local file = fileOpen(COL_FILENAME, true)
	if not file then return false end

	archive = {}
	local fileSize = fileGetSize(file)

	local filePos = 0
	while filePos < fileSize do
		-- First 4 bytes contain col version COLL/COL2/COL3
		fileSetPos(file, filePos + 4)
		-- Next 4 bytes contain file size after this value
		local colSize_byte1, colSize_byte2 = fileRead(file, 4):byte(1, 2)
		-- Reading the first two bytes gives us 65 KB
		local colSize = colSize_byte1 + colSize_byte2 * 256
		-- Next 22 bytes contain col name
		local colName = fileRead(file, 22)
		-- Null-terminated string
		colName = colName:sub(1, colName:find("\0")-1)
		-- Seek to start of col and read it all
		fileSetPos(file, filePos)
		local colFile = fileRead(file, colSize + 8)
		filePos = fileGetPos(file)

		table.insert(archive, {id = engineGetModelIDFromName(colName), data = colFile})
	end

	fileClose(file)
	return true
end

local function applyMapRemovals()
	for _, element in ipairs(getElementsByType("removeWorldObject", resourceRoot)) do
		updatePatches(element, false)
	end
end

-- Loading a map does not fire the individual editor creation events.
addEvent("syncMapSettings", true)
addEventHandler("syncMapSettings", root, function(_, mapChanged)
	if mapChanged and byModel then applyMapRemovals() end
end)

local function enablePatches()
	collisions = {}
	for i, entry in ipairs(archive) do
		if i % COL_LOAD_FRAME == 0 then coroutine.yield() end
		local col = engineLoadCOL(entry.data)
		if col then
			if engineReplaceCOL(col, entry.id) then
				table.insert(collisions, col)
			else
				destroyElement(col)
			end
		end
	end

	objects, byModel, hidden = {}, {}, {}
	for i, p in ipairs(placements) do
		if i % COL_CREATE_FRAME == 0 then coroutine.yield() end
		createPatch(p)
		byModel[p.id] = byModel[p.id] or {}
		table.insert(byModel[p.id], p)
	end
	applyMapRemovals()
end

local function disablePatches()
	byModel, hidden = nil, nil
	for i, entry in ipairs(archive) do
		if i % COL_RESTORE_FRAME == 0 then coroutine.yield() end
		engineRestoreCOL(entry.id)
	end
	for i, col in ipairs(collisions) do
		if i % COL_RESTORE_FRAME == 0 then coroutine.yield() end
		if isElement(col) then destroyElement(col) end
	end
	collisions = nil

	local count = 0
	for _, p in pairs(objects) do
		if count % COL_DESTROY_FRAME == 0 then coroutine.yield() end
		destroyPatch(p)
		count = count + 1
	end
	objects = nil
end

local worker, timer, requested
local initialized = false
local function runBatch()
	local ok, err = coroutine.resume(worker)
	if not ok then outputDebugString("Collision patches: " .. tostring(err), 1) end
	if coroutine.status(worker) == "suspended" then return end
	killTimer(timer)
	worker, timer = nil, nil
	if ok and requested ~= (collisions ~= nil) then toggleColPatch(requested) end
end

function toggleColPatch(value)
	requested = not not value
	if not initialized or worker then return true end
	if not archive or not placements then return false, false end
	local loaded = collisions ~= nil
	if loaded == requested then return false, loaded end

	worker = coroutine.create(requested and enablePatches or disablePatches)
	timer = setTimer(runBatch, 0, 0)
	runBatch()
	return true
end

function initializeColPatches()
	loadColPatchArchive()
	loadColPatchPlacements()
	initialized = true
	if requested then toggleColPatch(true) end
end
