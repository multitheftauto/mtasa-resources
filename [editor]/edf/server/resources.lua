local edf = EDFServer.definitions
local createdRepresentations = EDFServer.representations
local edfStarted = {}

addEventHandler("onResourceStart", root,
	function (resource)
		--stop here if the resource disables edf checking
		if getResourceInfo(resource,"edf:represent") == "false" then
			return
		end

		local manager = getResourceFromName("mapmanager")
		if manager and getResourceState(manager) == "running" and exports.mapmanager:isMap(resource) then
			outputDebugString('Going to represent map ' .. getResourceName(resource),0,180,180,255)
			-- if it's a map, represent it
			local startedResourceRoot = getResourceRootElement(resource)
			local startedResourceMaps = getElementChildren(startedResourceRoot)
			local gamemodes = exports.mapmanager:getGamemodesCompatibleWithMap(resource)

			for i,gamemode in ipairs(gamemodes) do
				if edf[gamemode] then
					for k, map in ipairs(startedResourceMaps) do
						local mapElements = getElementChildren(map)
						for k2, element in ipairs(mapElements) do
							edfRepresentElement(element, gamemode)
						end
					end
				end
			end
		else
			if edfStarted[resource] then return end
			local resourcename = getResourceName(resource)

			-- otherwise it may contain an edf definition
			local def = edfLoadDefinition(resource)
			-- stop here if it couldn't be loaded
			if not def then return end
			if edfStarted[resource] == false then
				edfStarted[resource] = true
			end
			-- Notify that the load has been successful
			outputConsole("Loaded definitions for '"..resourcename.."'.")
		end
	end
)

addEventHandler("onResourceStop", root,
	function (resource)
		if edfStarted[resource] then return end
		edfUnloadDefinition(resource)
		if createdRepresentations[resource] then
			for k, element in ipairs(createdRepresentations[resource]) do
				if isElement(element) then destroyElement(element) end
			end
			createdRepresentations[resource] = nil
		end
	end
)

function edfStartResource ( resource )
	if not getResourceName(resource) then
		return false
	elseif getResourceState(resource) == "running" then
		-- load the definition
		local def = edfLoadDefinition(resource)
		-- stop here if it couldn't be loaded
		if not def then return end
		edfStarted[resource] = true
		-- Notify that the load has been successful
		outputConsole("Loaded definitions for '"..getResourceName(resource).."'.")
		return true
	else
		edfStarted[resource] = false
		return startResource(resource,false,false,true,false,false,false,false,false,true)
	end
end

function edfStopResource ( resource )
	if not getResourceName(resource) or getResourceState ( resource ) ~= "running" then
		return false
	end
	edfStarted[resource] = nil
	return stopResource ( resource )
end
