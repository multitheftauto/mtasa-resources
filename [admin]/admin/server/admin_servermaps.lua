--[[**********************************
*
*	Multi Theft Auto - Admin Panel
*
*	admin_servermaps.lua
*
*	Original File by eXo|Flobu
*
**************************************]]

function getServerMaps (loadList)
	if client and type(loadList) ~= "boolean" then return end
	if checkClient( true, source, 'getServerMaps' ) then return end
	local tableOut = {}

	local mapmanager = getResourceFromName("mapmanager")

	if mapmanager and (getResourceState(mapmanager) ~= "running") then
	    mapmanager = nil
	end

	-- Check if 'mapmanager' resource exists
	if ( not mapmanager ) then
		-- 'mapmanager' resource doesn't exist, send fake data
		triggerClientEvent(source ,"getMaps_c", source, { }, nil, nil )
		return false;
	end

	if loadList then
		local gamemodes
		gamemodes = call(mapmanager, "getGamemodes")
		for id,gamemode in ipairs (gamemodes) do
			tableOut[id] = {}
			tableOut[id].name = getResourceInfo(gamemode, "name") or getResourceName(gamemode)
			tableOut[id].resname = getResourceName(gamemode)
			tableOut[id].maps = {}
			local maps = call(mapmanager, "getMapsCompatibleWithGamemode" , gamemode)
			for _,map in ipairs (maps) do
				table.insert(tableOut[id]["maps"] ,{name = getResourceInfo(map, "name") or getResourceName(map), resname = getResourceName(map)})
			end
			table.sort(tableOut[id]["maps"], sortCompareFunction)
		end
		table.sort((tableOut), sortCompareFunction)
		table.insert(tableOut, {name = "no gamemode", resname = "no gamemode", maps = {}})
		local countGmodes = #tableOut
		local maps = call(mapmanager, "getMapsCompatibleWithGamemode")
		for id,map in ipairs (maps) do
			table.insert(tableOut[countGmodes]["maps"] ,{name = getResourceInfo(map, "name") or getResourceName(map), resname = getResourceName(map)})
		end
		table.sort(tableOut[countGmodes]["maps"], sortCompareFunction)
	end
	local map = call(mapmanager, "getRunningGamemodeMap")
	local gamemode = call(mapmanager, "getRunningGamemode")
	gamemode = gamemode and getResourceName(gamemode) or "N/A"
	map = map and getResourceName(map) or "N/A"
	triggerClientEvent(source ,"getMaps_c", source, tableOut, gamemode, map)
end
addEvent("getMaps_s", true)
addEventHandler("getMaps_s", root, getServerMaps)

function startGamemodeMap(gamemode, map)
	if client then
		if type(gamemode) ~= "string" or type(map) ~= "string" or not getResourceFromName(map) then return end
		if gamemode ~= "no gamemode" and not getResourceFromName(gamemode) then return end
	end
	if checkClient( true, source, 'startGamemodeMap' ) then return end

	local mapmanager = getResourceFromName("mapmanager")

	if mapmanager and (getResourceState(mapmanager) ~= "running") then
	    mapmanager = nil
	end

	if ( not mapmanager ) then
		if ( source ) then
			outputChatBox ( "Please start the mapmanager resource to use this action.", source, 255, 0, 0 );
		end

		return false;
	end

	if gamemode == "no gamemode" then
		call(mapmanager, "changeGamemodeMap", getResourceFromName(map))
	else
		if gamemode == map then
			call(mapmanager, "changeGamemode", getResourceFromName(gamemode))
		else
			if gamemode == getResourceName(call(mapmanager, "getRunningGamemode")) then
				call(mapmanager, "changeGamemodeMap", getResourceFromName(map))
			else
				call(mapmanager, "changeGamemode", getResourceFromName(gamemode), getResourceFromName(map))
			end
		end
	end
end
addEvent("startGamemodeMap_s", true)
addEventHandler("startGamemodeMap_s", root, startGamemodeMap)

function deleteRevertMap(delete, mapResName, mapName)
	if client then
		if type(delete) ~= "boolean" or type(mapResName) ~= "string" or type(mapName) ~= "string" then return end
		local mapResource = getResourceFromName(mapResName)
		if not mapResource or getResourceInfo(mapResource, "type") ~= "map" then return end
		mapResName = getResourceName(mapResource)
	end
	if checkClient( true, source, 'deleteRevertMap' ) then return end
	outputDebugString("delete = "..tostring(delete).." mapResName = "..tostring(mapResName).." mapName = "..tostring(mapName))
	if mapResName then
		local success
		local map = getResourceFromName(mapResName)
		if delete then
			local gamemodes = getResourceInfo(map, "gamemodes")
			local setInfo = setResourceInfo(map, "gamemodes", "")
			local newfile = fileCreate(":"..mapResName.."/deleted")
			local flushInfo
			if newfile and gamemodes then
				fileWrite(newfile, gamemodes)
				flushInfo = fileFlush(newfile)
				fileClose(newfile)
			end
			outputDebugString("setinfo = "..tostring(setInfo).." flushInfo = "..tostring(flushInfo).." gamemodes = "..tostring(gamemodes))
			if setInfo and flushInfo then
				success = true
			end
		else
			local file = fileOpen(":"..mapResName.."/deleted")
			local fdel, setInfo
			if file then
				local gamemodes = fileRead(file, 100)
				fileClose(file)
				fdel = fileDelete(":"..mapResName.."/deleted")
				setInfo = setResourceInfo(map, "gamemodes", gamemodes)
			end
			outputDebugString("setinfo = "..tostring(setInfo).." fdel = "..tostring(fdel))
			if setInfo and fdel then
				success = true
			end
		end
		triggerClientEvent(source ,"deleteRevertMap_c", source, success, delete, mapName)
	end
end
addEvent("deleteRevertMap_s", true)
addEventHandler("deleteRevertMap_s", root, deleteRevertMap)


function setNextMap(mapName)
	if type(mapName) ~= "string" or mapName == "" then return end
	if checkClient( true, source, 'setNextMap', mapName ) then return end
	executeCommandHandler("nextmap", source, mapName)
end
addEvent("setNextMap_s", true)
addEventHandler("setNextMap_s", root,setNextMap)

function sortCompareFunction(s1, s2)
	if type(s1) == "table" and type(s2) == "table" then
		s1, s2 = s1.name, s2.name
	end
    s1, s2 = s1:lower(), s2:lower()
    if s1 == s2 then
        return false
    end
    local byte1, byte2 = string.byte(s1:sub(1,1)), string.byte(s2:sub(1,1))
    if not byte1 then
        return true
    elseif not byte2 then
        return false
    elseif byte1 < byte2 then
        return true
    elseif byte1 == byte2 then
        return sortCompareFunction(s1:sub(2), s2:sub(2))
    else
        return false
    end
end
