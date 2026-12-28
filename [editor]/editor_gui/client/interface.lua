local interfaces = {editor_main = true, edf = true, freecam = true, tooltip = true, freeroam = true}

local proxy = {
	__index = function(interface, method)
		local resource = interface.res
		return function(...)
			if getUserdataType(resource) ~= "resource-data" or getResourceState(resource) ~= "running" then return end
			return call(resource, method, ...)
		end
	end,
}

local function register(resource)
	if not resource then return end
	local name = getResourceName(resource)
	if interfaces[name] then
		_G[name] = setmetatable({res = resource}, proxy)
	end
end

addEventHandler("onClientResourceStart", root, register)
addEventHandler("onClientResourceStart", resourceRoot, function()
	for name in pairs(interfaces) do register(getResourceFromName(name)) end
end)
