-- The recorder sends the winning run after a delay, sometimes during a map change.
local pendingRuns = {}
addEventHandler("onPlayerFinish", root, function(rank, time)
	if rank ~= 1 or not playback or not playback.map or type(time) ~= "number" or time < 0 then return end
	pendingRuns[source] = { map = getResourceName(playback.map), time = time }
end)

addEventHandler("onPlayerQuit", root, function()
	pendingRuns[source] = nil
end)

local controls = {
	vehicle_fire = true, vehicle_secondary_fire = true, vehicle_left = true, vehicle_right = true,
	steer_forward = true, steer_back = true, accelerate = true, brake_reverse = true, horn = true,
	sub_mission = true, handbrake = true, vehicle_look_left = true, vehicle_look_right = true,
	special_control_left = true, special_control_right = true, special_control_down = true, special_control_up = true
}

local frameFields = {
	st = { "m", "p", "x", "y", "z", "rX", "rY", "rZ" },
	po = { "x", "y", "z", "rX", "rY", "rZ", "vX", "vY", "vZ", "lg", "h" },
	sp = {},
	k = { "k", "s" },
	v = { "m" },
	pi = { "i" }
}

local function validFrameValue(key, value)
	if key == "s" or key == "lg" then return type(value) == "boolean" end
	if key == "k" then return controls[value] end
	if key == "i" then return value == "n" or value == "r" end
	if type(value) ~= "number" or value ~= value or math.abs(value) >= math.huge then return false end
	if key == "m" then return value % 1 == 0 and value >= 400 and value <= 611 end
	if key == "p" then return value % 1 == 0 and value >= 0 and value <= 312 end
	return true
end

local function validRecording(recording, bestTime)
	if type(recording) ~= "table" or type(recording[1]) ~= "table" or recording[1].ty ~= "st" then return false end
	local count, previousTime = 0, 0
	for index in pairs(recording) do
		if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #recording then return false end
		count = count + 1
	end
	if count ~= #recording then return false end
	for index, frame in ipairs(recording) do
		if type(frame) ~= "table" or type(frame.t) ~= "number" or frame.t % 1 ~= 0 then return false end
		if frame.t < previousTime or frame.t > bestTime then return false end
		previousTime = frame.t
		local fields = frameFields[frame.ty]
		if not fields or (frame.ty == "st" and (index ~= 1 or frame.t ~= 0)) then return false end
		local fieldCount = 0
		for _ in pairs(frame) do fieldCount = fieldCount + 1 end
		if fieldCount ~= #fields + 2 then return false end
		for _, key in ipairs(fields) do
			if not validFrameValue(key, frame[key]) then return false end
		end
	end
	return true
end

addEvent( "onGhostDataReceive", true )

addEventHandler( "onGhostDataReceive", root,
	function( recording, bestTime, mapName )
		if not client or source ~= client then return end
		local run = pendingRuns[client]
		if not run or run.map ~= mapName or run.time ~= bestTime then return end
		if not validRecording(recording, bestTime) then return end
		local racer = getPlayerName(client)
		if not isBesttimeValidForRecording( recording, bestTime ) then
			outputDebugServer( "Received an invalid ghost recording", mapName, racer, " (Besttime not valid for recording. Error: " .. getRecordingBesttimeError( recording, bestTime ) .. ")" )
			return
		end

		pendingRuns[client] = nil
		outputDebugServer( "Saving ghost file", mapName, racer, " (Besttime dif: " .. getRecordingBesttimeError( recording, bestTime ) .. ")" )
		-- Create a backup in case of a cheater run
		local ghost = xmlLoadFile( "ghosts/" .. mapName .. ".ghost" )
		if ghost then
			local info = xmlFindChild( ghost, "i", 0 )
			local currentBestTime = math.huge
			if info then
				currentBestTime = tonumber( xmlNodeGetAttribute( info, "t" ) ) or math.huge
			end

			if currentBestTime ~= math.huge and currentBestTime - bestTime >= SUSPECT_CHEATER_LIMIT then -- Cheater?
				outputDebug( "Creating a backup file for " .. mapName .. ".backup" )
				copyFile( "ghosts/" .. mapName .. ".ghost", "ghosts/" .. mapName .. ".backup" )
			end
			xmlUnloadFile( ghost )
		end

		ghost = xmlCreateFile( "ghosts/" .. mapName .. ".ghost", "ghost" )
		if ghost then
			local info = xmlCreateChild( ghost, "i" )
			if info then
				xmlNodeSetAttribute( info, "r", tostring( racer ) )
				xmlNodeSetAttribute( info, "t", tostring( bestTime ) )
			end

			for _, info2 in ipairs( recording ) do
				local node = xmlCreateChild( ghost, "n" )
				for k, v in pairs( info2 ) do
					if type(v) == "number" then
						xmlNodeSetAttribute( node, tostring( k ), math.floor(v * 10000 + 0.5) / 10000 )
					else
						xmlNodeSetAttribute( node, tostring( k ), tostring( v ) )
					end
				end
			end
			xmlSaveFile( ghost )
			xmlUnloadFile( ghost )
		else
			outputDebug( "Failed to create a ghost file!" )
		end
	end
)
