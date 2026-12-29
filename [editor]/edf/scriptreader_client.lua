local downloads = {}

addEvent("requestScriptDownloads", true)
addEventHandler("requestScriptDownloads", root, function(info, name, version)
	local paths = {}
	for i, file in ipairs(info) do paths[i] = file.path end
	if #paths == 0 then return end
	downloads[name] = {paths = paths, version = version, scripts = {}, remaining = #paths}
	triggerServerEvent("requestSendScripts", root, paths, name, version)
end)

addEventHandler("onClientResourceStop", root, function(resource)
	downloads[getResourceName(resource)] = nil
end)

addEvent("downloadScript", true)
addEventHandler("downloadScript", root, function(script, id, name, version)
	local pending = downloads[name]
	if not pending or pending.version ~= version or not pending.paths[id] or pending.scripts[id] then return end
	pending.scripts[id] = script
	pending.remaining = pending.remaining - 1
	if pending.remaining > 0 then return end
	downloads[name] = nil

	-- The server can deliver files out of order. Execute in declaration order.
	local env = getEDFScriptEnvironment(name)
	for index, text in ipairs(pending.scripts) do
		local chunk, err = loadstring(text)
		if not chunk then
			outputDebugString("Error: " .. name .. "/" .. pending.paths[index] .. ": " .. err)
			return
		end
		setfenv(chunk, env)()
	end
	if type(env.onStart) == "function" then env.onStart() end
end)
