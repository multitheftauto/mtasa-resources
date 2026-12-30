-- Offset pairs keep the outline intact when a map element is moved or cloned.
-- Bound the pairwise crossing check on incoming edits.
Polygon = {limit = 256}

function Polygon.isShape(kind)
	return kind == "editorColShape" or kind == "editorColPolygon"
end

-- An empty string survives previews, undo and bulk edits as an explicit reset.
local function height(element, values, key)
	local value = values[key]
	if value == nil then value = element and getElementData(element, key, false) or "" end
	if value == "" then return nil end
	local number = tonumber(value)
	if not number or not (math.abs(number) <= 3.402823466e38) then return false end
	return number
end

function validatePolygonHeights(element, values)
	local low = height(element, values, "minZ")
	local high = height(element, values, "maxZ")
	if low == false or high == false then
		return false, "Enter a number for each Z limit or leave it blank."
	end
	if low and high and low > high then
		return false, "Minimum Z cannot exceed maximum Z."
	end
	return true
end

local function side(a, b, p)
	return (b.x-a.x)*(p.y-a.y) - (b.y-a.y)*(p.x-a.x)
end

-- Return perimeter order for drawing and native vertex order for createWater.
-- MTA wants left/right then the tip, or bottom left/right then top left/right.
function Polygon.waterCorners(points)
	if type(points) ~= "table" or (#points ~= 3 and #points ~= 4) then return end
	local ring, x, y = {}, 0, 0
	for i = 1, #points do
		local p = points[i]
		if type(p) ~= "table" or type(p.x) ~= "number" or type(p.y) ~= "number"
			or p.x % 2 ~= 0 or p.y % 2 ~= 0 or math.abs(p.x) > 3000 or math.abs(p.y) > 3000 then return end
		for _, q in ipairs(ring) do
			if math.abs(p.x-q.x) > 5996 or math.abs(p.y-q.y) > 5996 then return end
		end
		ring[i] = {x=p.x, y=p.y}
		x, y = x+p.x, y+p.y
	end
	x, y = x/#ring, y/#ring
	table.sort(ring, function(a, b)
		return math.atan2(a.y-y, a.x-x) < math.atan2(b.y-y, b.x-x)
	end)
	local vertices
	for i, a in ipairs(ring) do
		local b, c = ring[i%#ring+1], ring[(i+1)%#ring+1]
		if side(a, b, c) <= 0 then return end
		if #ring == 3 then
			if a.x > b.x then a, b = b, a end
			-- Unequal legs can render with a shorter diagonal than the stored outline.
			if a.y == b.y and (c.x == a.x or c.x == b.x) and b.x-a.x == math.abs(c.y-a.y) then
				vertices = {a,b,c}
			end
		else
			local d = ring[(i+2)%4+1]
			-- GTA renders four-point water as an axis-aligned rectangle.
			if a.x < b.x and a.y < d.y and a.y == b.y and d.y == c.y and a.x == d.x and b.x == c.x then
				vertices = {a,b,d,c}
			end
		end
	end
	if vertices then return ring, vertices, x, y end
end

local function crosses(a, b, c, d)
	if math.max(a.x,b.x) < math.min(c.x,d.x) or math.max(c.x,d.x) < math.min(a.x,b.x)
		or math.max(a.y,b.y) < math.min(c.y,d.y) or math.max(c.y,d.y) < math.min(a.y,b.y) then return false end
	return side(a,b,c)*side(a,b,d) <= 0 and side(c,d,a)*side(c,d,b) <= 0
end

function Polygon.valid(points)
	local n = #points
	if n < 3 or n > Polygon.limit then return false end
	local area = 0
	for i, a in ipairs(points) do
		local b = points[i % n + 1]
		if a.x == b.x and a.y == b.y then return false end
		area = area + a.x*b.y - a.y*b.x
		for j = i + 2, n do
			if not (i == 1 and j == n) and crosses(a, b, points[j], points[j % n + 1]) then return false end
		end
	end
	return math.abs(area) > 0.000001
end

function Polygon.contains(points, x, y)
	local inside, a = false, points[#points]
	for _, b in ipairs(points) do
		if (a.y > y) ~= (b.y > y) and x < a.x + (y-a.y)*(b.x-a.x)/(b.y-a.y) then
			inside = not inside
		end
		a = b
	end
	return inside
end

function Polygon.encode(points, x, y)
	local values = {}
	for i, point in ipairs(points) do
		values[i] = ("%.6f,%.6f"):format(point.x - x, point.y - y)
	end
	return table.concat(values, ",")
end

function Polygon.decode(text)
	if type(text) ~= "string" or #text > Polygon.limit * 64 then return end
	local values = split(text, 44)
	if #values % 2 ~= 0 or #values > Polygon.limit * 2 then return end
	local points = {}
	for i = 1, #values, 2 do
		local x, y = tonumber(values[i]), tonumber(values[i+1])
		if not x or not y or not (math.abs(x) < math.huge and math.abs(y) < math.huge) then return end
		points[#points+1] = {x = x, y = y}
	end
	if Polygon.valid(points) then return points end
end
