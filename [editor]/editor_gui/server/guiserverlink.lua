local dialogEvents = {
	open = "openShowDialog",
	saveAs = "saveAsShowDialog",
}

addEvent("loadsave_getResources", true)
function loadsave_getResources(dialog, player)
	local event = dialogEvents[dialog]
	if not event then return false end

	player = client or player or source
	local mapmanager = exports.mapmanager
	local resources = {}
	for _, resource in ipairs(getResources()) do
		local name = getResourceName(resource)
		if mapmanager:isMap(resource) then
			local modes = {}
			for i, mode in ipairs(mapmanager:getGamemodesCompatibleWithMap(resource)) do
				modes[i] = getResourceName(mode)
			end
			resources[#resources + 1] = {
				name = name, type = "map", gamemodes = table.concat(modes, ","),
				version = getResourceInfo(resource, "version") or "",
			}
		elseif dialog == "saveAs" then
			resources[#resources + 1] = {name = name, type = "resource"}
		end
	end
	table.sort(resources, function(a, b) return a.name < b.name end)
	triggerClientEvent(player, event, player, resources, get("*editor_main.mapResourceOrganizationalDirectory"))
end
addEventHandler ( "loadsave_getResources", root, loadsave_getResources )


function outputMessage ( text, player, r, g, b, time )
	player = player or root
	return triggerClientEvent ( player, "doOutputMessage", player, text, r, g, b, time )
end
