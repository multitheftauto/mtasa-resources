local constructors = EDFServer.constructors

--Returns an element's position, or its posX/Y/Z element data, or false
function edfGetElementPosition(element)
	local px, py, pz
	if constructors[getElementType(element)] then
		px, py, pz = getElementPosition(element)
	else
		local handle = edfGetHandle(element)
		if handle then
			px, py, pz = getElementPosition(handle)
		else
			px = tonumber(getElementData(element,"posX"))
			py = tonumber(getElementData(element,"posY"))
			pz = tonumber(getElementData(element,"posZ"))
		end
	end

	if px and py and pz then
		return px, py, pz
	else
		return false
	end
end

--Returns an element's rotation, or its rotX/Y/Z element data, or 0,0,0
function edfGetElementRotation(element)
	local etype = getElementType(element)
	local rx, ry, rz
	if isRotatableMarker(element) then
		return edfGetMarkerRotation(element)
	end
	if etype == "object" or etype == "vehicle" or etype == "player" or etype == "ped" then
		rx, ry, rz = getElementRotation(element)
	else
		local handle = edfGetHandle(element)
		if handle then
			rx, ry, rz = getElementRotation(handle, getHandleRotationOrder(handle))
		else
			rx = tonumber(getElementData(element,"rotX"))
			ry = tonumber(getElementData(element,"rotY"))
			-- old race maps use rotation="360" instead of rotX/Y/Z
			rz = tonumber(getElementData(element,"rotZ")) or tonumber(getElementData(element,"rotation"))
		end
	end

	return rx or 0, ry or 0, rz or 0
end

--Returns an element's scale, or its scale element data, or false
function edfGetElementScale(element)
	local scale
	local etype = getElementType(element)
	if etype == "object" then
		scale = getObjectScale(element)
		if type(scale) ~= "table" then
			scale = select(1, scale) or 1
		end
	else
		local handle = edfGetHandle(element)
		if handle then
			scale = getObjectScale(handle)
			if type(scale) == "table" then
				scale = select(1, scale) or 1
			end
		else
			scale = tonumber(getElementData(element,"scale"))
		end
	end

	if scale then
		return scale
	else
		return false
	end
end

--Sets an element's position, or its posX/Y/Z element data
function edfSetElementPosition(element, px, py, pz)
	local ancestor = edfGetAncestor(element) or element
	setElementData(ancestor, "position", {px, py, pz})
	if isRotatableMarker(element) then
		if not edfMoveMarker(element, px, py, pz) then return false end
		triggerEvent("onElementPropertyChanged", ancestor, "position")
		return true
	end
	if constructors[getElementType(element)] then
		if setElementPosition(element, px, py, pz) then
			triggerEvent ( "onElementPropertyChanged", ancestor, "position" )
			return true
		end
	else
		local handle = edfGetHandle(element)
		if handle then
			if setElementPosition(handle, px, py, pz) then
				triggerEvent ( "onElementPropertyChanged", ancestor, "position" )
				return true
			end
		else
			setElementData(element, "posX", px or 0)
			setElementData(element, "posY", py or 0)
			setElementData(element, "posZ", pz or 0)
			triggerEvent ( "onElementPropertyChanged", ancestor, "position" )
			return true
		end
	end
	return false
end

--Sets an element's rotation, or its rotX/Y/Z element data
function edfSetElementRotation(element, rx, ry, rz, rotOrder)
	local ancestor = edfGetAncestor(element) or element
	if isRotatableMarker(element) then
		if not edfSetMarkerRotation(element, rx, ry, rz) then return false end
		triggerEvent("onElementPropertyChanged", ancestor, "rotation")
		return true
	end
	setElementData(ancestor, "rotation", {rx, ry, rz, rotOrder})
	local etype = getElementType(element)
	if etype == "object" or etype == "vehicle" then
		if rx and ry and rz and setElementRotation(element, rx, ry, rz, rotOrder) then
			triggerEvent ( "onElementPropertyChanged", ancestor, "rotation" )
			return true
		end
	elseif etype == "player" or etype == "ped" then
		if setElementRotation(element, 0, 0, rz, rotOrder) then
			triggerEvent ( "onElementPropertyChanged", ancestor, "rotation" )
			return true
		end
	else
		local handle = edfGetHandle(element)
		if handle then
			if not rotOrder or rotOrder == "default" then
				rotOrder = getHandleRotationOrder(handle)
			end
			if setElementRotation(handle, rx, ry, rz, rotOrder) then
				triggerEvent ( "onElementPropertyChanged", ancestor, "rotation" )
				return true
			end
		else
			setElementData(element, "rotX", rx or 0)
			setElementData(element, "rotY", ry or 0)
			setElementData(element, "rotZ", rz or 0)
			triggerEvent ( "onElementPropertyChanged", ancestor, "rotation" )
			return true
		end
	end
	return false
end

--Sets an element's scale, or its scale element data
function edfSetElementScale(element, scale)
	local ancestor = edfGetAncestor(element) or element
	if type(scale) == "table" then
		scale = scale[1]
	end
	local etype = getElementType(element)
	if etype == "object" then
		if setObjectScale(element, scale) then
			setElementData(ancestor, "scale", scale)
			triggerEvent ( "onElementPropertyChanged", ancestor, "scale" )
			return true
		end
	else
		local handle = edfGetHandle(element)
		if handle then
			if setObjectScale(handle, scale) then
				setElementData(ancestor, "scale", scale)
				triggerEvent ( "onElementPropertyChanged", ancestor, "scale" )
				return true
			end
		else
			setElementData(element, "scale", scale or 1)
			setElementData(ancestor, "scale", scale)
			triggerEvent ( "onElementPropertyChanged", ancestor, "scale" )
			return true
		end
	end
	return false
end

function edfGetElementInterior(element)
	return getElementInterior(element) or tonumber(getElementData(element, "interior")) or 0
end

function edfSetElementInterior(element, interior)
	if setElementInterior(element, interior) then
		if getElementChildrenCount( element ) > 0 then
			for k, child in ipairs( getElementChildren( element ) ) do
				if edfGetParent(child) == edfGetParent(element) then
					edfSetElementInterior( child, interior )
				end
			end
		end
		return true
	end
	return false
end

function edfGetElementDimension(element)
	return getElementDimension(element) or tonumber(getElementData(element, "edf:dimension")) or 0
end

function edfGetElementAlpha(element)
	return getElementAlpha(element) or tonumber(getElementData(element, "alpha")) or 255
end

function edfSetElementDimension(element, dimension)
	local success = setElementDimension(element, dimension)
	if (not success) then -- For some unknown reason peds sometimes can't get their dimension set, MTA bug
		return false
	end
	if getElementChildrenCount( element ) > 0 then
		for k, child in ipairs( getElementChildren( element ) ) do
			if edfGetParent(child) == edfGetParent(element) then
				edfSetElementDimension( child, dimension )
			end
		end
	end
	return true
end

function edfSetElementAlpha(element, alpha)
	if setElementAlpha(element, alpha) then
		if getElementChildrenCount( element ) > 0 then
			for k, child in ipairs( getElementChildren( element ) ) do
				if edfGetParent(child) == edfGetParent(element) then
					edfSetElementAlpha( child, alpha )
				end
			end
		end
		return true
	end
	return false
end
