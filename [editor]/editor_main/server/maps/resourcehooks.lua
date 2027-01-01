local mapState = EditorState.map

function insertResourceFile ( resource, path, filetype )
	local metaPath = ':' .. getResourceName(resource) .. '/meta.xml'
	local metaNode = xmlLoadFile ( metaPath )
	if not metaNode then
		outputDebugString ( "insertResourceFile: Could not load " .. metaPath, 1 )
		return false
	end
	local node = xmlCreateChild ( metaNode, filetype )
	if not node then
		xmlUnloadFile ( metaNode )
		return false
	end
	local success = xmlNodeSetAttribute ( node, "src", path ) and xmlSaveFile ( metaNode )
	xmlUnloadFile ( metaNode )
	return success
end

function removeEditorResourceFile(resource, path, filetype)
	local prefix = ":" .. getResourceName(resource) .. "/"
	local meta = xmlLoadFile(prefix .. "meta.xml")
	if not meta then return false end
	local found = false
	for _, node in ipairs(xmlNodeGetChildren(meta)) do
		if xmlNodeGetName(node) == filetype and xmlNodeGetAttribute(node, "src") == path then
			if not xmlDestroyNode(node) then
				xmlUnloadFile(meta)
				return false
			end
			found = true
		end
	end
	local saved = found and xmlSaveFile(meta)
	xmlUnloadFile(meta)
	if not saved then return false end
	return not fileExists(prefix .. path) or fileDelete(prefix .. path)
end

local quickRemove = { map=true, setting=true }

-- Edit the staged copy only. Keep unrelated metadata on ordinary saves.
function clearResourceMeta(xml, quick, preserve)
	local oldInfo = {}
	for _, node in ipairs(xmlNodeGetChildren(xml)) do
		local tag = xmlNodeGetName(node)
		local src = xmlNodeGetAttribute(node, "src") or ""
		if tag == "info" then oldInfo = xmlNodeGetAttributes(node) end
		if not preserve or quickRemove[tag] or (not quick and (tag == "info" or tag == "oop" or tag == "settings"))
			or (tag == "script" and src:match("^mapEditorScriptingExtension_[sc]%.lua$"))
			or (not quick and (tag == "script" or tag == "file" or tag == "config" or tag == "html")) then
			xmlDestroyNode(node)
		end
	end
	return oldInfo
end

function getResourceFiles ( resource, fileType )
	local resourceExists = false
	for i, res in ipairs(getResources()) do
		if ( res == resource) then
			resourceExists = true
			break
		end
	end
	if (not resourceExists) then return false, "no resource" end
	resource = getResourceName(resource)
	if (not resource) then return false, "no resource" end
	local meta = xmlLoadFile ( ':' .. resource .. '/' .. "meta.xml" )
	if not meta then return false, "no meta" end
	local files = {}
	local fileAttributes = {}
	local i = 0
	while xmlFindChild ( meta, fileType, i ) ~= false do
		local node = xmlFindChild ( meta, fileType, i )
		local file = xmlNodeGetAttribute ( node, "src" )
		if not file or file == "" then
			xmlUnloadFile(meta)
			return false, "Missing src on " .. fileType .. " in meta.xml"
		end
		local otherAttributes = xmlNodeGetAttributes ( node )
		otherAttributes.src = nil
		if fileAttributes[file] then
			outputDebugString("getResourceFiles: Found duplicate meta entry in '".. resource .."' (".. fileType .. " - ".. file .. ")")
		else
			fileAttributes[file] = otherAttributes
			table.insert ( files, file )
		end
		i = i + 1
	end
	xmlUnloadFile ( meta )
	return files,fileAttributes
end

local function recursiveDimensionSet(baseElement, dimension)
	for i, element in ipairs(getElementChildren(baseElement)) do
		recursiveDimensionSet(element, dimension)
	end
	setElementDimension(baseElement, dimension)
end

function flattenTree ( baseElement, newParent, newEditorParent, resourceTable )
	local tick = getTickCount()
	resourceTable = resourceTable or {}

	for i, element in ipairs(getElementChildren(baseElement)) do
		mapState.flattenedCount = mapState.flattenedCount + 1
		local elementType = getElementType(element)
		if (elementType == "vehicle" and getVehicleType(element) == "Train") then
			setTrainDerailed(element, true)
			local x, y, z = getElementPosition(element)
			setElementPosition(element, x, y, z)
		end
		if not resourceTable[elementType] then
			resourceTable[elementType] = edf.edfGetResourceForElementType(elementType)
		end

		if resourceTable[elementType] and not edf.edfIsRepresentation(element) then
			local fromResource = resourceTable[elementType]
			local edfElements = EditorState.definitions.loaded[fromResource].elements
			local elementDimension = edf.edfGetElementDimension(element) or 0
			-- Custom map nodes carry their dimension as an XML attribute.
			if elementType == "editorEffect" or elementType == "editorLight" or elementType == "editorSearchLight" or elementType == "editorSound" or Polygon.isShape(elementType) then
				elementDimension = tonumber(getElementData(element, "dimension", false)) or elementDimension
			end

			if elementType == "editorEffect" or elementType == "editorLight" or elementType == "editorSearchLight" or elementType == "editorSound" then
				setElementInterior(element, tonumber(getElementData(element, "interior", false)) or 0)
			end
			-- Older maps omitted looped for one-shot sounds. New saves always write it.
			if elementType == "editorSound" and not getElementData(element, "looped", false) then
				setElementData(element, "looped", "false")
			end
			local creationParameters = {}
			for dataField, dataDefinition in pairs(edfElements[elementType].data) do
				local propertyData = edf.edfGetElementProperty(element, dataField)
				if propertyData then
					creationParameters[dataField] = propertyData
				elseif dataDefinition.required then
					creationParameters[dataField] = dataDefinition.default
				end
			end
			creationParameters.position = {edf.edfGetElementPosition(element)}
			creationParameters.rotation = {edf.edfGetElementRotation(element)}
			creationParameters.scale = edf.edfGetElementScale(element)
			creationParameters.interior = edf.edfGetElementInterior(element) or nil
			creationParameters.alpha = edf.edfGetElementAlpha(element) or 255

			local editorElement = edf.edfRepresentElement(element, fromResource, creationParameters, true, nil, mapState.container)
			if not editorElement then return false end
			if newEditorParent then
				setElementData(editorElement, "me:parent", newEditorParent)
			end
			assignID(editorElement)
			if not setElementParent(editorElement, newParent) then return false end
			recursiveDimensionSet(editorElement, getWorkingDimension())
			ElementEdit.makeStatic(editorElement)

			setElementData(editorElement, "me:dimension", elementDimension)

			if not flattenTree(element, newParent, editorElement, resourceTable) then return false end
		end

		if getTickCount() >= tick + 500 or ( EditorState.debugLoadSave and i < 40 ) then
			triggerClientEvent(root, "saveLoadProgressBar", root, mapState.flattenedCount)
			coroutine.yield()
			tick = getTickCount()
		end
	end
	return true
end
