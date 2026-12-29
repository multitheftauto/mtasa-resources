--[[
	Collection of functions to detect if a line hits a shape

	Special thanks to Rayco "XeNMaX" Hernandez García for his BIG help.
]]

local Vector3D = {}
Vector3D.__index = Vector3D
collisionTest = {Vector3D = Vector3D}

function Vector3D:new(x, y, z)
	return setmetatable({x = x or 0, y = y or 0, z = z or 0}, Vector3D)
end

function Vector3D:Module()
	return math.sqrt(self.x * self.x + self.y * self.y + self.z * self.z)
end

local function difference(a, b)
	return Vector3D:new(a.x - b.x, a.y - b.y, a.z - b.z)
end

local function pointAt(origin, direction, distance)
	return Vector3D:new(origin.x + direction.x * distance,
		origin.y + direction.y * distance, origin.z + direction.z * distance)
end

-- Clip the camera segment against each pair of faces in model space.
function collisionTest.Box(start, finish, matrix, bounds)
	local center = matrix[4]
	local x, y, z = start.x - center[1], start.y - center[2], start.z - center[3]
	local d = difference(finish, start)
	local near, far = 0, 1
	for i = 1, 3 do
		local axis = matrix[i]
		local origin = x * axis[1] + y * axis[2] + z * axis[3]
		local delta = d.x * axis[1] + d.y * axis[2] + d.z * axis[3]
		local low, high = bounds[i], bounds[i + 3]
		if delta == 0 then
			if origin < low or origin > high then return end
		else
			local a, b = (low - origin) / delta, (high - origin) / delta
			if a > b then a, b = b, a end
			near, far = math.max(near, a), math.min(far, b)
			if near > far then return end
		end
	end
	if near > 0 then return pointAt(start, d, near) end
end

function collisionTest.Rectangle(start, finish, center, sizeX, sizeY)
	local direction = difference(finish, start)
	if direction.z == 0 then return end
	local t = (center.z - start.z) / direction.z
	if t < 0 or t > 1 then return end
	local hit = pointAt(start, direction, t)
	if math.abs(hit.x - center.x) <= math.abs(sizeX)/2 and math.abs(hit.y - center.y) <= math.abs(sizeY)/2 then
		return hit
	end
end

function collisionTest.Sphere(start, finish, center, radius)
	local direction = difference(finish, start)
	local offset = difference(start, center)
	local a = direction.x^2 + direction.y^2 + direction.z^2
	local b = 2 * (offset.x * direction.x + offset.y * direction.y + offset.z * direction.z)
	local c = offset.x^2 + offset.y^2 + offset.z^2 - radius^2
	local delta = b^2 - 4 * a * c
	if delta < 0 or a == 0 then return end
	local distance = (-b - math.sqrt(delta)) / (2 * a)
	if distance > 0 and distance <= 1 then return pointAt(start, direction, distance) end
end

function collisionTest.Cylinder(start, finish, center, radius, height)
	local d = difference(finish, start)
	local p = difference(start, center)
	local half = height / 2
	-- Intersect the height interval with the interval inside the circular footprint.
	local low, high = -math.huge, math.huge
	if d.z == 0 then
		if math.abs(p.z) > half then return end
	else
		low, high = (-half - p.z) / d.z, (half - p.z) / d.z
		if low > high then low, high = high, low end
	end

	local a = d.x^2 + d.y^2
	local c = p.x^2 + p.y^2 - radius^2
	if a == 0 then
		if c > 0 then return end
	else
		local b = p.x * d.x + p.y * d.y
		local delta = b * b - c * a
		if delta < 0 then return end
		local root = math.sqrt(delta)
		low = math.max(low, (-b - root) / a)
		high = math.min(high, (-b + root) / a)
	end
	if low >= 0 and low <= 1 and low <= high then return pointAt(start, d, low) end
end
