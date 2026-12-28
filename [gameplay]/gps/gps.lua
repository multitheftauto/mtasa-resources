local floor = math.floor

local allowedRPC = {
	calculatePathByCoords = true,
	calculatePathByNodeIDs = true
}

local function getAreaID(x, y)
	return floor((y + 3000)/750)*8 + floor((x + 3000)/750)
end

local function getNodeByID(db, nodeID)
	local areaID = floor(nodeID / 65536)
	if db and db[areaID] then
		return db[areaID][nodeID]
	end
	return nil
end

local function findNodeClosestToPoint(db, x, y, z)
	local areaID = getAreaID(x, y)
	local minDist, minNode
	local nodeX, nodeY, dist
	if db and db[areaID] then
		for id,node in pairs(db[areaID]) do
			nodeX, nodeY = node.x, node.y
			dist = (x - nodeX)*(x - nodeX) + (y - nodeY)*(y - nodeY)
			if not minDist or dist < minDist then
				minDist = dist
				minNode = node
			end
		end
	end
	return minNode
end

local function calculatePath(db, nodeFrom, nodeTo)
	if not nodeFrom or not nodeTo then
		return false
	end

	local next = next

	local g = { [nodeFrom] = 0 }		-- { node = g }
	local hcache = {}					-- { node = h }
	local parent = {}					-- { node = parent }
	local openheap = MinHeap.new()

	local function h(node)
		if hcache[node] then
			return hcache[node]
		end
		local x, y, z = node.x - nodeTo.x, node.y - nodeTo.y, node.z - nodeTo.z
		hcache[node] = x*x + y*y + z*z
		return hcache[node]
	end
	local nodeMT = {
		__lt = function(a, b)
			return g[a] + h(a) <  g[b] + h(b)
		end,
		__le = function(a, b)
			if not g[a] or not g[b] then
				outputConsole(debug.traceback())
			end
			return g[a] + h(a) <= g[b] + h(b)
		end
	}
	setmetatable(nodeFrom, nodeMT)
	openheap:insertvalue(nodeFrom)

	local current
	while not openheap:empty() do
		current = openheap:deleteindex(0)
		if current == nodeTo then
			break
		end

		if current and current.neighbours then
			for id,distance in pairs(current.neighbours) do
				local successor = getNodeByID(db, id)
				if successor then
					local successor_g = g[current] + distance*distance
					if not g[successor] or g[successor] > successor_g then
						setmetatable(successor, nodeMT)

						g[successor] = successor_g
						openheap:insertvalue(successor)
						parent[successor] = current
					end
				end
			end
		end
	end

	if current == nodeTo then
		local path = {}
		repeat
			table.insert(path, 1, current)
			current = parent[current]
		until not current
		return path
	else
		return false
	end
end

function calculatePathByCoords(x1, y1, z1, x2, y2, z2)
	if not tonumber(x1) or not tonumber(y1) or not tonumber(x2) or not tonumber(y2) then
		return false
	end
	local fromNode = findNodeClosestToPoint(vehicleNodes, tonumber(x1), tonumber(y1), tonumber(z1))
	local toNode = findNodeClosestToPoint(vehicleNodes, tonumber(x2), tonumber(y2), tonumber(z2))
	if fromNode and toNode then
		return calculatePath(vehicleNodes, fromNode, toNode)
	end
	return false
end

function calculatePathByNodeIDs(node1, node2)
	if not tonumber(node1) or not tonumber(node2) then
		return false
	end
	node1 = getNodeByID(vehicleNodes, tonumber(node1))
	node2 = getNodeByID(vehicleNodes, tonumber(node2))
	if node1 and node2 then
		return calculatePath(vehicleNodes, node1, node2)
	else
		return false
	end
end

addEvent('onServerCall', true)
addEventHandler('onServerCall', root,
	function(fnName, ...)
		if allowedRPC[fnName] and _G[fnName] then
			_G[fnName](...)
		end
	end
)

addEvent('onServerCallback', true)
addEventHandler('onServerCallback', root,
	function(crID, fnName, ...)
		if allowedRPC[fnName] and _G[fnName] then
			triggerClientEvent(client, 'onServerCallbackReply', resourceRoot, crID, _G[fnName](...))
		end
	end
)

addEvent('gps_spawnPlayer', true)
addEventHandler('gps_spawnPlayer', root,
	function(x, y, z)
		if client and client == source then
			x, y, z = tonumber(x), tonumber(y), tonumber(z)
			if x and y and z then
				spawnPlayer(client, x, y, z)
			end
		end
	end
)
