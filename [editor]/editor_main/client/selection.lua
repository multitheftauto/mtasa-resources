local editor = EditorState

local g_arrowMarkerSizeRatio = 0.4 --Multiplied by the element's radius
local g_arrowMarkerMinSize = 0.5 --The Absolute minimum size the marker can be

local g_editorBlip

local g_lock = {}

local disabledCollisions = {}

local attachable = {
	blip = true,
	editorEffect = true, editorSound = true, editorLight = true, editorSearchLight = true,
	radararea = true,
	editorColShape = true,
	editorColPolygon = true,
	marker = true,
	vehicle = true,
	pickup = true,
	object = true,
	building = true,
	ped = true,
	water = true,
}

addEventHandler("doSelectElement", root,
	function (submode, shortcut, created)
		submode = submode or editor.MOUSE_SUBMODE
		if selectElement(source, submode, shortcut) and created and submode == editor.MOUSE_SUBMODE
			and getElementType(source) == "vehicle" then
			-- A short zoom from a previous edit can stop the placement ray above the road.
			Movement.restorePlacementRange()
		end
	end
)

function pickupSelectedElement()
	if ( editor.submode == editor.KEYBOARD_SUBMODE ) then
		local element = editor.selectedElement
		if Group.active then return Group.pick(element, editor.MOUSE_SUBMODE) end
		selectElement(element,editor.MOUSE_SUBMODE)
	end
end

local function disableRepresentationCollisions(element)
	for _, child in ipairs(getElementChildren(element)) do
		if edf.edfGetParent(child) == element then
			if getElementType(child) == "object" and getElementCollisionsEnabled(child) then
				setElementCollisionsEnabled(child, false)
				disabledCollisions[child] = true
			end
			disableRepresentationCollisions(child)
		end
	end
end

function Movement.getForSubmode(submode)
	if submode == editor.KEYBOARD_SUBMODE then
		return Movement.keyboard
	elseif submode == editor.MOUSE_SUBMODE then
		return editor.mode == editor.CAMERA_MODE and Movement.freecam or Movement.cursor
	end
	error("Element selection submode is invalid", 2)
end

-- PUBLIC
function selectElement(element, submode, shortcut, dropreleaseLock, dropclonedrop, ignoreProperties, group)
	local openProperties
	submode = submode or editor.submode

	if not isElement(element) then return end

	if isColPatchObject(element) then return end

	local ancestor = edf.edfGetAncestor(element)
	local locked = getElementData(ancestor, "me:locked")
	if locked and locked ~= localPlayer then
		local owner = isElement(locked) and getElementType(locked) == "player" and getPlayerName(locked)
		editor_gui.outputMessage("Cannot select element, it is being controlled by " .. (owner or "another player"), 255,255,255)
		return false
	end

	if not triggerEvent("onClientElementSelect", element, submode, shortcut) then return false end
	if editor.selectedElement and dropElement(dropreleaseLock, dropclonedrop) == false then return false end

	if getElementType(element) == "vehicle" and getVehicleType(element) == "Train" then
		setTrainDerailed(element, true)
	end

	element = ancestor
	local handle  = edf.edfGetHandle(element)

	if not handle then
		if attachable[getElementType(element)] then
			handle = element
		else
			handle = nil
		end
	end

	assert(handle == nil or isElement(handle), "Bad handle ["..tostring(handle).."] for element: "..getElementType(element))

	-- if we can position this element, grab it and add the markers
	if handle then
		local movement = Movement.getForSubmode(submode)
		if submode == editor.MOUSE_SUBMODE then
			-- Allow the cursor to point through the dragged element.
			disableRepresentationCollisions(element)
		end

		assert(movement.attachElement(handle), "movement failed when attaching element: " .. tostring(getElementType(element)))
	end

	Group.cancelPendingClone()
	editor.submode = submode
	editor.selectedPart = handle
	editor.selectedElement = element

	if handle then
		-- Radar elements, water and collision shapes have their own editor highlights.
		local kind = getElementType(handle)
		if kind ~= "blip" and kind ~= "editorEffect" and kind ~= "editorLight" and kind ~= "editorSearchLight" and kind ~= "editorSound" and kind ~= "water" and kind ~= "radararea" and not Polygon.isShape(kind) then
			g_editorBlip = createBlipAttachedTo(handle, 0, 2, 255, 255, 0, 255)
			if submode == editor.KEYBOARD_SUBMODE then createArrowMarker(handle) end
		end
	elseif not ignoreProperties then
		editor_gui.openPropertiesBox(element, false, shortcut)
		openProperties = true
	end

	-- fix for local elements
	if group then
		Group.begin(group, disableRepresentationCollisions)
	elseif not isElementLocal(element) then
		Movement.begin(handle)
		triggerServerEvent("onElementSelect", element)
	end

	if ( shortcut ) then
		if not openProperties then
			editor_gui.openPropertiesBox( element, false, shortcut )
		end
	end

	Group.updateHUD()
	outputConsole("Attached element: " .. getElementType(element))
	return true
end

local function detachSelection()
	for child in pairs(disabledCollisions) do
		if isElement(child) then setElementCollisionsEnabled(child, true) end
		disabledCollisions[child] = nil
	end
	if not editor.selectedPart then return end
	Movement.getForSubmode(editor.submode).detachElement()
	if isElement(g_editorBlip) then destroyElement(g_editorBlip) end
	g_editorBlip = nil
	if editor.submode == editor.KEYBOARD_SUBMODE then
		showGridlines(false)
		if isElement(editor.arrowMarker) then destroyElement(editor.arrowMarker) end
		editor.arrowMarker = nil
	end
end

function dropElement(releaseLock,clonedrop,operation,properties)
	if not editor.selectedElement or not isElement(editor.selectedElement) then
		return false
	end

	-- trigger client selection events
	if not triggerEvent("onClientElementDrop", editor.selectedElement) then return false end

	if releaseLock ~= false then
		releaseLock = true
	end

	detachSelection()
	local grouped = Group.active
	local clone = clonedrop and EditorState.modifierDown("clone_drop")
	if grouped then
		Group.finish(operation or (clone and "clone"), clone, properties)
	else
		Movement.sync(editor.selectedElement, editor.selectedPart, true, releaseLock)
	end

	-- Clear rotation as it can be rotated by other players
	clearElementQuat(editor.selectedElement)

	local droppedElement = editor.selectedElement
	editor.selectedElement = false
	editor.selectedPart = false

	Group.updateHUD()
	outputConsole("Detached element.")

	if clone and not grouped then
		return doCloneElement(droppedElement)
	else
		return true
	end
end

function getSelectedElement()
	return editor.selectedElement or false
end

function getSubmode()
	return editor.submode
end

function destroySelectedElement(key)
	if Group.active then return dropElement(true, false, "delete") end
	if key then
		editor_gui.restoreSelectedElement()
	end
	if editor.selectedElement then
		local element = editor.selectedElement
		if not dropElement(false) then return false end

		-- fix for local elements
		if isElementLocal(element) then
			outputDebugString("Cannot destroy local element.")
			return false
		end

		return triggerServerEvent("doDestroyElement", element)
	end
end

function createElement_cmd(cmd, elementType, resourceName)
	if elementType and resourceName then
		doCreateElement(elementType, resourceName)
	else
		outputConsole("* Syntax: /"..cmd.." <type> <from-definition>")
	end
end

function cloneSelectedElement()
	if Group.active then return dropElement(true, false, "clone") end
	if editor.selectedElement then
		if editor.submode == editor.KEYBOARD_SUBMODE then
			editor_gui.outputMessage ( "WARNING: The selected element has been cloned on top of itself.", 255, 130, 0 )
		end
		doCloneElement ( editor.selectedElement, editor.submode )
	end
end

function lockSelectedElement(element,state)
	local targetElement = isElement(element) and element or getTargetedElement()
	if targetElement then
		targetElement = edf.edfGetAncestor(targetElement)
		if isElementLocked(targetElement) == state then return end
		if g_lock[targetElement] then
			g_lock[targetElement] = nil
			editor_gui.outputMessage("You have unlocked this element.", 50,255,50)
		else
			g_lock[targetElement] = true
			editor_gui.outputMessage("You have locked this element.", 50,255,50)
		end
	end
end

function isElementLocked(element)
	if isElement(element) then
		return g_lock[element] or false
	end
end

addEventHandler("onClientElementDestroy", root, function()
	g_lock[source] = nil
	if Group.contains(source) then
		detachSelection()
		Group.finish("cancel")
		editor.selectedElement, editor.selectedPart = false, false
		Group.updateHUD()
		return
	end
	disabledCollisions[source] = nil
	if source ~= editor.selectedElement and source ~= editor.selectedPart then return end
	detachSelection()
	if source ~= editor.selectedElement and isElement(editor.selectedElement) then
		Movement.sync(editor.selectedElement, nil, true, true)
	end
	editor.selectedElement, editor.selectedPart = false, false
	Group.updateHUD()
end)

function updateArrowMarker( element )
	if not editor.arrowMarker then return end

	element = element or editor.selectedPart
	if not isElement(element) then return end

	local radius = edf.edfGetElementRadius(element) or 1

	local offsetZ = radius + 1
	local markerSize = math.max(g_arrowMarkerMinSize,g_arrowMarkerSizeRatio*radius)

	if isElementAttached(editor.arrowMarker) then
		detachElements(editor.arrowMarker, getElementAttachedTo(editor.arrowMarker))
	end
	setMarkerSize(editor.arrowMarker, markerSize)
	attachElements(editor.arrowMarker, element, 0, 0, offsetZ)
	showGridlines ( element )
end

function createArrowMarker( handle )
	if not handle or not isElement(handle) then return end

	if editor.arrowMarker then destroyElement(editor.arrowMarker) end

	editor.arrowMarker = createMarker(0, 0, 0, "arrow", .5, 255, 255, 0, 255)
	setElementDimension(editor.arrowMarker, getWorkingDimension())
	updateArrowMarker( handle )
end

function setMovementType( movementType )
	if editor.arrowMarker then
		if movementType == "move" then
			setMarkerColor(editor.arrowMarker, 255, 255, 0)
		elseif movementType == "rotate" or movementType == "rotate_world" then
			setMarkerColor(editor.arrowMarker, 0, 255, 0)
		elseif movementType == "rotate_local" then
			setMarkerColor(editor.arrowMarker, 0, 255, 255)
		end
	end
end
