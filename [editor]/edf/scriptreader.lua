local clientScripts = {}
local bom = string.char(0xEF, 0xBB, 0xBF)

local function getScript(path, resource)
	local name = getResourceName(resource)
	local file = fileOpen(":" .. name .. "/" .. path, true)
	if not file then return false end
	local size = fileGetSize(file)
	local text = size > 0 and fileRead(file, size) or ""
	fileClose(file)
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
		clientScripts[resource] = files
		triggerClientEvent("requestScriptDownloads", root, files.info, getResourceName(resource))
	end
end

addEvent("requestSendScripts", true)
addEventHandler("requestSendScripts", root, function(paths, name)
	if not client or type(paths) ~= "table" or type(name) ~= "string" then return end
	local files = clientScripts[getResourceFromName(name)]
	if not files then return end
	for id, info in ipairs(files.info) do
		if paths[id] == info.path then
			local text = files.scripts[info.path]
			if #text + #name <= 65535 then
				triggerClientEvent(client, "downloadScript", client, text, id, name)
			else
				outputDebugString("Error: " .. name .. "/" .. info.path .. ": This script is too large to download")
			end
		end
	end
end)

addEventHandler("onPlayerJoin", root, function()
	if getElementData(getResourceRootElement(getResourceFromName("editor_main")), "g_in_test") then return end
	for resource, files in pairs(clientScripts) do
		triggerClientEvent(source, "requestScriptDownloads", root, files.info, getResourceName(resource))
	end
end)

addEventHandler("onResourceStop", root, function(resource)
	clientScripts[resource] = nil
end)
