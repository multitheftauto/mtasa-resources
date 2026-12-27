local WORKING_DIMENSION = 200

function getWorkingDimension()
	return WORKING_DIMENSION
end

local clientSide = localPlayer ~= nil
local startEvent = clientSide and "onClientResourceStart" or "onResourceStart"
local dependency = clientSide and "freecam" or "mapmanager"
local interfaces = {edf = true, editor_gui = true, [dependency] = true}

local proxy = {
	__index = function(interface, method)
		local resource = interface.res
		if clientSide and (getUserdataType(resource) ~= "resource-data" or getResourceState(resource) ~= "running") then
			return
		end
		return function(...) return call(resource, method, ...) end
	end,
}

local function register(resource)
	if not resource then return end
	local name = getResourceName(resource)
	if interfaces[name] then
		_G[name] = setmetatable({res = resource}, proxy)
	end
end

addEventHandler(startEvent, root, register)
addEventHandler(startEvent, resourceRoot, function()
	for name in pairs(interfaces) do register(getResourceFromName(name)) end
end)

function isInterfaceLoaded()
	return edf ~= nil and _G[dependency] ~= nil
end
