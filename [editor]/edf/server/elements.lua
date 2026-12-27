local thisResource = getThisResource()

--Returns a custom element's invisible handle
function edfGetHandle( edfElement )
	return getElementData(edfElement, "edf:handle") or false
end

--Returns whether or not an element is part of an edf element's representation
function edfIsRepresentation( elem )
	return getElementData(elem, "edf:rep")
end

--Returns an element's EDF parent
function edfGetParent( repPart )
	if getElementData(repPart, "edf:rep") then
		return getElementParent(repPart)
	else
		return repPart
	end
end

--Returns an element's EDF ancestor
function edfGetAncestor( repPart )
	if getElementData(repPart, "edf:rep") then
		return edfGetAncestor( getElementParent(repPart) )
	else
		return repPart
	end
end

--Returns a custom element's creator resource
function edfGetCreatorResource( edfElement )
	local resourceName = getElementData( edfElement, "edf:creatorResource" )
	if resourceName then
		return getResourceFromName( resourceName )
	else
		return thisResource
	end
end

--Forcefully sets the creator resource
function edfSetCreatorResource( edfElement, creator )
	return setElementData( edfElement, "edf:creatorResource", getResourceName(creator) )
end

--Returns a custom element's creator client
function edfGetCreatorClient( edfElement )
	return getElementData( edfElement, "edf:creatorClient" )
end

--Forcefully sets the creator client
function edfSetCreatorClient( edfElement, creator )
	return setElementData( edfElement, "edf:creatorClient", creator )
end
