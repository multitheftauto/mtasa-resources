-- Each loaded EDF resource owns the handlers registered through its script environment.
local clientSide = isClient()
local environments = {}

function getEDFScriptEnvironment(resource)
	if environments[resource] then return environments[resource].env end
	local env = setmetatable({}, {__index = _G})
	local events, commands, keys = {}, {}, {}

	local function register(list, args, success)
		if not success then return false end
		table.insert(list, args)
		return true
	end

	local function remove(list, unregister, matches)
		local removed = false
		for i = #list, 1, -1 do
			local args = list[i]
			if matches(args) and unregister(unpack(args)) then
				table.remove(list, i)
				removed = true
			end
		end
		return removed
	end

	function env.addEventHandler(name, target, fn, propagate)
		if type(name) ~= "string" or not isElement(target) or type(fn) ~= "function" then return false end
		return register(events, {name, target, fn}, addEventHandler(name, target, fn, propagate ~= false))
	end

	function env.removeEventHandler(name, target, fn)
		if not isElement(target) then return false end
		return remove(events, removeEventHandler, function(args)
			return args[1] == name and args[2] == target and args[3] == fn
		end)
	end

	function env.addCommandHandler(name, fn, restricted, sensitive)
		if type(name) ~= "string" or type(fn) ~= "function" then return false end
		if clientSide then
			return register(commands, {name, fn}, addCommandHandler(name, fn, restricted ~= false))
		end
		return register(commands, {name, fn}, addCommandHandler(name, fn, restricted == true, sensitive ~= false))
	end

	function env.removeCommandHandler(name, fn)
		return remove(commands, removeCommandHandler, function(args)
			return args[1] == name and args[2] == fn
		end)
	end

	-- Server key bindings have a leading player argument.
	local keyIndex = clientSide and 1 or 2
	local function validKey(args)
		if type(args[keyIndex]) ~= "string" then return false end
		return clientSide or (isElement(args[1]) and getElementType(args[1]) == "player")
	end

	function env.bindKey(...)
		local args = {...}
		local handler = args[keyIndex + 2]
		if not validKey(args) or type(args[keyIndex + 1]) ~= "string" then return false end
		if type(handler) ~= "function" and type(handler) ~= "string" then return false end
		return register(keys, args, bindKey(...))
	end

	function env.unbindKey(...)
		local args = {...}
		if not validKey(args) then return false end
		local state, handler = args[keyIndex + 1], args[keyIndex + 2]
		return remove(keys, unbindKey, function(bound)
			return (clientSide or args[1] == bound[1]) and args[keyIndex] == bound[keyIndex]
				and (not state or state == bound[keyIndex + 1])
				and (not handler or handler == bound[keyIndex + 2])
		end)
	end

	local function cleanup()
		if type(env.onStop) == "function" then
			local ok, err = pcall(env.onStop)
			if not ok then outputDebugString(tostring(err), 1) end
		end
		for _, args in ipairs(events) do
			if isElement(args[2]) then removeEventHandler(unpack(args)) end
		end
		for _, args in ipairs(keys) do
			if validKey(args) then unbindKey(unpack(args)) end
		end
		for _, args in ipairs(commands) do removeCommandHandler(unpack(args)) end
		environments[resource] = nil
	end

	environments[resource] = {env = env, cleanup = cleanup}
	return env
end

addEventHandler(clientSide and "onClientResourceStop" or "onResourceStop", root, function(resource)
	local key = clientSide and getResourceName(resource) or resource
	if environments[key] then environments[key].cleanup() end
end)
