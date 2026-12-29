local visibleElements = {object=true, vehicle=true, marker=true, pickup=true, ped=true}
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
	if not visibleElements[getElementType(element)] then return false end
	local x, y, z = getElementPosition(element)
	if not x then return false end

	local radius = edf.edfGetElementRadius(element)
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
