local clientScripts, ready, waiting = {}, {}, {}
local version = 0
local thisResource = getThisResource()
local bom = string.char(0xEF, 0xBB, 0xBF)

local function getScript(path, resource)
	local name = getResourceName(resource)
	local file = fileOpen(":" .. name .. "/" .. path, true)
	if not file then return false end
	local size = fileGetSize(file)
	local text = ""
	if size > 0 then text = fileRead(file, size) end
	fileClose(file)
	if not text or #text ~= size then
		outputDebugString("Error reading " .. name .. "/" .. path, 1)
		return false
	end
	if text:sub(1, 3) == bom then text = text:sub(4) end
	local chunk, err = loadstring(text, path)
	if not chunk then
		outputDebugString("Error: " .. name .. "/" .. path .. ": " .. err)
		return false
	end
	return text, chunk
end

function readScripts(server, clientFiles, resource)
	local env
	for _, path in ipairs(server) do
		local text, chunk = getScript(path, resource)
		if text then
			env = env or getEDFScriptEnvironment(resource)
			setfenv(chunk, env)()
		end
	end
	if env and type(env.onStart) == "function" then env.onStart() end

	local files = {info = {}, scripts = {}}
	for _, path in ipairs(clientFiles) do
		local text = getScript(path, resource)
		if text then
			table.insert(files.info, {path = path})
			files.scripts[path] = text
		end
	end
	clientScripts[resource] = nil
	if #files.info > 0 then
		version = version + 1
		files.version = version
		clientScripts[resource] = files
		for player in pairs(ready) do
			triggerClientEvent(player, "requestScriptDownloads", root, files.info, getResourceName(resource), version)
		end
	end
end

addEvent("requestSendScripts", true)
addEventHandler("requestSendScripts", root, function(paths, name, requestedVersion)
	if not client or type(paths) ~= "table" or type(name) ~= "string" then return end
	local files = clientScripts[getResourceFromName(name)]
	if not files or files.version ~= requestedVersion then return end
	for id, info in ipairs(files.info) do
		if paths[id] == info.path then
			local text = files.scripts[info.path]
			if #text + #name <= 65535 then
				triggerClientEvent(client, "downloadScript", client, text, id, name, files.version)
			else
				triggerLatentClientEvent(client, "downloadScript", 100000, false, client, text, id, name, files.version)
			end
		end
	end
end)

local function sendScripts(player)
	ready[player] = true
	for resource, files in pairs(clientScripts) do
		triggerClientEvent(player, "requestScriptDownloads", root, files.info, getResourceName(resource), files.version)
	end
end

addEventHandler("onPlayerResourceStart", root, function(resource)
	if resource ~= thisResource then return end
	local editor = getResourceFromName("editor_main")
	if editor and getElementData(getResourceRootElement(editor), "g_in_test") then
		waiting[source] = true
	else
		sendScripts(source)
	end
end)

addEvent("editor.fullTestEnded", false)
addEventHandler("editor.fullTestEnded", root, function()
	for player in pairs(waiting) do sendScripts(player) end
	waiting = {}
end)

addEventHandler("onPlayerQuit", root, function()
	ready[source], waiting[source] = nil, nil
end)

addEventHandler("onResourceStop", root, function(resource)
	clientScripts[resource] = nil
end)
