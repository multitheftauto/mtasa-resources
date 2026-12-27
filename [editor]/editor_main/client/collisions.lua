--[[
	Collection of functions to detect if a line hits a shape

	Special thanks to Rayco "XeNMaX" Hernandez García for his BIG help.
]]

local ZERO_TOLERANCE = 0.000001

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

collisionTest.Rectangle = function(lineStart, lineEnd, rectangleCenter, sizeX, sizeY )
    -- check if line intersects rectangle around element

	lineEnd.x = rectangleCenter.x * lineEnd.x
	lineEnd.y = rectangleCenter.y * lineEnd.y
	lineEnd.z = rectangleCenter.z

	if lineEnd.x < (rectangleCenter.x + sizeX/2) and lineEnd.x > (rectangleCenter.x - sizeX/2) then
		if lineEnd.y < (rectangleCenter.y + sizeY/2) and lineEnd.y > (rectangleCenter.y - sizeY/2) then
			return lineEnd
		end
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
	if distance > 0 then return pointAt(start, direction, distance) end
end

local function insideCap(p, d, t, radiusSquared)
	local x, y = p.x + t * d.x, p.y + t * d.y
	return x * x + y * y <= radiusSquared
end

function collisionTest.Cylinder(start, finish, center, radius, height)
	local d = difference(finish, start)
	local length = d:Module()
	if length == 0 then return nil end
	d.x, d.y, d.z = d.x / length, d.y / length, d.z / length
	local p = difference(start, center)
	local half = height / 2
	local radiusSquared = radius * radius
	local nearest

	-- Intersect the two end caps and restrict side hits to their height range.
	local low, high = -math.huge, math.huge
	if math.abs(d.z) <= ZERO_TOLERANCE then
		if math.abs(p.z) > half then return nil end
	elseif math.abs(d.z) >= 1 - ZERO_TOLERANCE then
		if radiusSquared - p.x * p.x - p.y * p.y < 0 then return nil end
		nearest = (d.z > 0 and -p.z or p.z) - half
	else
		local inverse = 1 / d.z
		low, high = (-half - p.z) * inverse, (half - p.z) * inverse
		if low > high then low, high = high, low end
		if insideCap(p, d, low, radiusSquared) then
			nearest = low
		elseif insideCap(p, d, high, radiusSquared) then
			nearest = high
		end
	end

	if math.abs(d.z) < 1 - ZERO_TOLERANCE and nearest ~= low then
		local a = d.x * d.x + d.y * d.y
		local b = p.x * d.x + p.y * d.y
		local c = p.x * p.x + p.y * p.y - radiusSquared
		local delta = b * b - c * a
		if delta < 0 then return nil end
		local root = delta > ZERO_TOLERANCE and math.sqrt(delta) or 0
		local side = (-b - root) / a
		if side < low then side = (-b + root) / a end
		if side >= low and side <= high then nearest = side end
	end

	-- Keep entry hits only, matching the editor's selection behaviour.
	if not nearest or nearest < 0 then return nil end
	return pointAt(start, d, nearest)
end
