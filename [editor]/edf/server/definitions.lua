local edf = EDFServer.definitions
local createdRepresentations = EDFServer.representations
local thisResource = getThisResource()

--Loads [fromResource]'s definition to edf[inResource] (alreadyLoaded is for circular-inclusion protection purposes)
function edfLoadDefinition(fromResource, inResource, alreadyLoaded)
	local fromResourceName = getResourceName(fromResource)

	--get the EDF filename
	local definitionName = getResourceInfo(fromResource, "edf:definition")
	if not definitionName then
		return false
	end
	--try to load it
	local definitionRoot = xmlLoadFile(':' .. getResourceName(fromResource) .. '/' .. definitionName)
	if not definitionRoot then
		outputDebugString(fromResourceName .. ': couldn\'t load edf file', 1)
		return false
	end

	--if we weren't told where to load it, it's in the def for the same resource we loaded it from
	if not inResource then inResource = fromResource end

	--create a new table if there is no definition loaded
	edf[inResource] = edf[inResource] or {}
	local definition = edf[inResource]

	--store the definition name
	definition.definitionName = xmlNodeGetAttribute(definitionRoot,"name")

	createdRepresentations[inResource] = {}

	--load all extended resources to be used as a base, and avoid circular extension
	local extends = xmlNodeGetAttribute(definitionRoot,"extends")
	if extends then
		--get all extended resource names separated by commas
		extends = split(extends,44)

		alreadyLoaded = alreadyLoaded or {}
		alreadyLoaded[fromResourceName] = true

		--for each resource it extends
		for k, extendedResourceName in ipairs(extends) do
			-- ignore it if it's the base definition, as it's always loaded
			if extendedResourceName ~= getResourceName(thisResource) then
				if alreadyLoaded[extendedResourceName] then
					outputDebugString("You can't extend resource '"..extendedResourceName.."'s EDF with '"..fromResourceName.."' twice.",2)
				else
					--if there's no circular extensions, load the def
					alreadyLoaded[extendedResourceName] = true
					local extendedResource = getResourceFromName(extendedResourceName)
					edfLoadDefinition(extendedResource, fromResource, alreadyLoaded)
				end
			end
		end
	end

	local serverScripts, clientScripts = EDFServer.parseDefinition(definitionRoot, definition)
	readScripts(serverScripts,clientScripts,fromResource)
	--if we've reached this point, trigger the load event
	local triggerFrom = root
	if getResourceState(fromResource) == "running" then
		triggerFrom = getResourceRootElement(fromResource)
	end
	triggerEvent("onEDFLoad",triggerFrom,fromResource)

	xmlUnloadFile(definitionRoot)

	return true
end

--Unloads [resource]'s definition
function edfUnloadDefinition(resource)
	--Destroy the actual custom elements
	if not edf[resource] then return false end
	for elementName,dataTable in pairs(edf[resource].elements) do
		for i,element in ipairs(getElementsByType(elementName)) do
			if edfGetCreatorResource(element) == resource then
				destroyElement( element )
			end
		end
	end
	edf[resource] = nil

	triggerEvent("onEDFUnload",root,resource)

	return true
end

--Returns a list of resources whose defs are loaded
function edfGetLoadedEDFResources()
	local loadedDefinitions = {}
	for resource in pairs(edf) do
		table.insert(loadedDefinitions, resource)
	end

	return loadedDefinitions
end

--Returns a full def for a resource
function edfGetDefinition(fromResource)
	if edf[fromResource] == nil then
		outputDebugString("edfGetDefinition: The definition from resource '"..tostring(getResourceName(fromResource)).."' isn't loaded.",1)
		return false
	else
		return edf[fromResource]
	end
end

function edfHasDefinition(resource)
	return not not getResourceInfo(resource, "edf:definition")
end

-- Basic types belong to EDF itself. Only return custom type owners here.
function edfGetResourceForElementType(elementType)
	for resource, definition in pairs(edf) do
		if resource ~= thisResource and definition.elements[elementType] then
			return resource
		end
	end
	return nil
end
