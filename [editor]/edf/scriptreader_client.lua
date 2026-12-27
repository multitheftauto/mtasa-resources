local downloads = {}

addEvent("requestScriptDownloads", true)
addEventHandler("requestScriptDownloads", root, function(info, name)
	local paths = {}
	for i, file in ipairs(info) do paths[i] = file.path end
	if #paths == 0 then return end
	downloads[name] = {paths = paths, scripts = {}, remaining = #paths}
	triggerServerEvent("requestSendScripts", root, paths, name)
end)

addEventHandler("onClientResourceStop", root, function(resource)
	downloads[getResourceName(resource)] = nil
end)

addEvent("downloadScript", true)
addEventHandler("downloadScript", root, function(script, id, name)
	local pending = downloads[name]
	if not pending or not pending.paths[id] or pending.scripts[id] then return end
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
		if type(env.onStart) == "function" then env.onStart() end
	end
end)
