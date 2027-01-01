local visibleElements = {editorEffect=true, editorSound=true, editorLight=true, editorSearchLight=true, water=true, object=true, vehicle=true, marker=true, pickup=true, ped=true, blip=true, radararea=true, editorColShape=true, editorColPolygon=true}
local pending

function cancelAutoSnap()
	if not pending then return end
	removeEventHandler("onClientRender", root, pending)
	pending = nil
end

function autoSnap(element, retry)
	cancelAutoSnap()
	if not isElement(element) then return false end
	local owner = edf.edfGetAncestor(element)
	if not owner then return false end
	element = edf.edfGetHandle(owner) or owner
	local kind = getElementType(element)
	if not visibleElements[kind] then return false end
	local x, y, z = getElementPosition(element)
	if not x then return false end

	local radius
	if kind == "blip" or kind == "editorEffect" or kind == "editorLight" or kind == "editorSearchLight" or kind == "editorSound" then
		-- Blips have no model radius. Frame the editor icon from 10 units away.
		radius = 2
	elseif kind == "editorColPolygon" then
		local extent = 0
		for _, offset in ipairs(split(getElementData(element, "points", false) or "", 44)) do
			extent = math.max(extent, math.abs(tonumber(offset) or 0))
		end
		local low = tonumber(getElementData(element, "minZ", false))
		local high = tonumber(getElementData(element, "maxZ", false))
		z = low and high and (low + high) / 2 or low or high or z
		radius = math.max(2, extent * 0.7, low and high and (high - low) / 3 or 0)
	elseif kind == "editorColShape" then
		local shape = getElementData(element, "type")
		local box = shape == "Rectangle" or shape == "Cuboid"
		local h = (shape == "Cuboid" or shape == "Tube") and getElementData(element, "height") or 0
		z = z + h / 2
		local span = box and math.max(getElementData(element, "width"), getElementData(element, "depth")) or 2 * getElementData(element, "radius")
		radius = math.max(2, span / 3, h / 3)
	elseif kind == "water" then
		radius = 2
		for i = 1, 4 do
			local vx, vy = getWaterVertexPosition(element, i)
			if not vx then break end
			radius = math.max(radius, math.abs(vx-x)*2/3, math.abs(vy-y)*2/3)
		end
	elseif kind == "radararea" then
		local w, h = getRadarAreaSize(element)
		x, y = x + w / 2, y + h / 2
		z = getGroundPosition(x, y, 1000) or 0
		radius = math.max(2, math.max(math.abs(w), math.abs(h)) / 3)
	else
		radius = edf.edfGetElementRadius(element)
	end
	if not radius or radius <= 0 then
		if retry then return false end
		-- Use a fallback while the model streams in, then retry once.
		radius = 5
		pending = function() autoSnap(owner, true) end
		addEventHandler("onClientRender", root, pending)
	end
	local cx, cy, cz, lx, ly, lz, roll, fov = getCameraMatrix()
	local distance = getDistanceBetweenPoints3D(cx, cy, cz, lx, ly, lz)
	if distance == 0 then return false end
	local ratio = radius * 5 / distance
	return setCameraMatrix(x + (cx - lx) * ratio, y + (cy - ly) * ratio, z + (cz - lz) * ratio, x, y, z, roll, fov)
end
