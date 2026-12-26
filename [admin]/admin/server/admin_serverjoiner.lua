--
--
-- admin_serverjoiner.lua
--
-- Delays triggerClientEvent until the client is ready.
-- Based on _triggequeue.lua from amx.
-- Should be high up in meta.xml.
--

---------------------------------------------------------------------------
--
-- Variables
--
---------------------------------------------------------------------------
local _triggerClientEvent = triggerClientEvent
local playerData = {}			-- { player = { loaded = bool, pending = {...} } }


---------------------------------------------------------------------------
--
-- Events
--
---------------------------------------------------------------------------
addEventHandler('onResourceStart', resourceRoot,
	function()
		for i,player in ipairs(getElementsByType('player')) do
			playerData[player] = { loaded = false, pending = {} }
		end
	end
)

addEventHandler('onPlayerJoin', root,
	function()
		playerData[source] = { loaded = false, pending = {} }
	end
)

addEventHandler('onPlayerQuit', root,
	function()
		playerData[source] = nil
	end
)

-- New player loaded

local function onPlayerResourceStart(resourceElement)
	local adminResource = resourceElement == resource

	if not adminResource then
		return
	end

	if not playerData[source] then
		return
	end

	playerData[source].loaded = true

	-- Do queued events

	for _, eventData in ipairs(playerData[source].pending) do
		if isElement(eventData.source) then
			_triggerClientEvent(source, eventData.name, eventData.source, unpack(eventData.args))
		end
	end

	playerData[source].pending = nil
end
addEventHandler("onPlayerResourceStart", root, onPlayerResourceStart)

---------------------------------------------------------------------------
--
-- Functions
--
---------------------------------------------------------------------------
local function addToQueue(player, name, source, args)
	for i,a in pairs(args) do
		if type(a) == 'table' then
			args[i] = table.deepcopy(a)
		end
	end
	table.insert(playerData[player].pending, { name = name, source = source, args = args })
end


function triggerClientEvent( triggerFor, name, theElement, ... )
	local args = { ... }
	if type(triggerFor) == 'string' then
		table.insert(args, 1, theElement)
		theElement = name
		name = triggerFor
		triggerFor = nil
	end

	triggerFor = triggerFor or root
	if triggerFor == root or type(triggerFor) == "table" then
		local readyPlayers = {}
		local function collect(player, data)
			if not data then return end
			if data.loaded then
				readyPlayers[#readyPlayers + 1] = player
			else
				addToQueue(player, name, theElement, args)
			end
		end
		if triggerFor == root then
			for player, data in pairs(playerData) do
				collect(player, data)
			end
		else
			for _, player in ipairs(triggerFor) do
				collect(player, playerData[player])
			end
		end
		if #readyPlayers > 0 then
			_triggerClientEvent(readyPlayers, name, theElement, unpack(args))
		end
	elseif playerData[triggerFor] then
		-- trigger for single player
		if playerData[triggerFor].loaded then
			_triggerClientEvent(triggerFor, name, theElement, unpack(args))
		else
			addToQueue(triggerFor, name, theElement, args)
		end
	end
end


---------------------------------------------------------------------------
--
-- Util
--
---------------------------------------------------------------------------
function table.deepcopy(t1)
	local known = {}
	local function _deepcopy(t)
		local result = {}
		for k,v in pairs(t) do
			if type(v) == 'table' then
				if not known[v] then
					known[v] = _deepcopy(v)
				end
				result[k] = known[v]
			else
				result[k] = v
			end
		end
		return result
	end
	return _deepcopy(t1)
end

