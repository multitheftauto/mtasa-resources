addEvent "onClientGUIMouseDown"
addEvent "onClientDropDownSelect"
addEvent "onClientDropDownOpen"

addEvent "onClientControlBrowserLaunch"
addEvent "onClientControlBrowserClose"

-- Prototypes share the control methods below. Each create call owns its
-- widgets, child controls, event handlers and key bindings.
editingControl = {}

local function destroyElementsInTable( t )
	for name, guiElement in pairs( t ) do
		if type(guiElement) == "table" then
			destroyElementsInTable(guiElement)
		elseif isElement(guiElement) then
			destroyElement(guiElement)
		end
	end
end

local base = {
	create = function( control, info )
		info = info or {}
		if not getmetatable(info) then
			setmetatable(info, control.default)
		end

		local newControl = setmetatable({}, {__index = control})
		newControl.GUI = {}
		newControl.WGUI = {}
		newControl.handlers = {}
		newControl.binds = {}
		newControl.changeHandlers = {}
		newControl.children = {}

		-- Apply common values for controls
		newControl.datafield = info.datafield
		newControl.label = info.label

		return newControl:constructor(info)
	end,

	getLabel = function( control )
		return control.label
	end,

	getType = function( control )
		return control.name
	end,

	getDataField = function( control )
		return control.datafield
	end,

	destroy = function( control )
		if control.changeHandler then
			removeEventHandler(unpack(control.changeHandler))
		end
		for i, packedHandler in ipairs( control.handlers ) do
			removeEventHandler(unpack(packedHandler))
		end
		for i, packedBind in ipairs(control.binds) do
			unbindKey(unpack(packedBind))
		end
		for name, childControl in pairs( control.children ) do
			childControl:destroy()
		end
		destroyElementsInTable( control.GUI )
		destroyElementsInTable( control.WGUI )
		setmetatable(control, nil)
	end,

	setChangeHandler = function ( control, mtaEvent, fromElement, handlerFunction, getPropagated )
		if control.changeHandler then
			removeEventHandler(unpack(control.changeHandler))
		end
		fromElement = fromElement or root
		local wrapperFunction = function(...) handlerFunction(control, ...) end
		control.changeHandler = { mtaEvent, fromElement, wrapperFunction }
		addEventHandler(mtaEvent, fromElement, wrapperFunction, (getPropagated == true))
	end,

	addChangeHandler = function ( control, handlerFunction )
		if not handlerFunction then error("handlerFunction is nil", 2) end
		table.insert( control.changeHandlers, handlerFunction )
	end,

	callChangeHandlers = function ( control )
		for k,handler in ipairs(control.changeHandlers) do
			handler( control )
		end
	end,

	addHandler = function ( control, mtaEvent, fromElement, handlerFunction, getPropagated )
		if not handlerFunction then error("handlerFunction is nil", 2) end
		fromElement = fromElement or root
		-- generate a function that sends the control, then the parameters, to the real handler
		local wrapperFunction = function(...) handlerFunction(control, ...) end
		-- register it in a table so we can remove it on destroy
		table.insert( control.handlers, {mtaEvent, fromElement, wrapperFunction} )
		-- register it as the event's handler
		addEventHandler( mtaEvent, fromElement, wrapperFunction, (getPropagated == true) )

		return #control.handlers
	end,

	removeHandler = function ( control, handlerIndex )
		local packedHandler = control.handlers[handlerIndex or #control.handlers]
		if packedHandler then
			table.remove(control.handlers, handlerIndex)
			return removeEventHandler(unpack(packedHandler))
		else
			return false
		end
	end,

	addBind = function ( control, key, keyState, handlerFunction, ... )
		if not handlerFunction then error("handlerFunction is nil", 2) end
		local wrapperFunction = function(...) handlerFunction(control, ...) end
		table.insert( control.binds, {key, keyState, wrapperFunction} )
		bindKey(key, keyState, wrapperFunction, ...)

		return #control.binds
	end,

	removeBind = function ( control, bindIndex )
		local packedBind = control.binds[bindIndex or #control.binds]
		if packedBind then
			table.remove(control.binds, bindIndex)
			return unbindKey(unpack(packedBind))
		else
			return false
		end
	end,
}
base.__index = base

function base:screenPosition(element)
	local x,y = guiGetPosition(element,false)
	local parent = getElementParent(element)
	while getElementType(parent) ~= "guiroot" do
		local parentX,parentY = guiGetPosition(parent,false)
		x = x + parentX
		y = y + parentY
		if getElementType(parent) == "gui-window" then --Account for the title bar
			y = y + 20
		end
		parent = getElementParent(parent)
	end
	local width,height = guiGetSize(element,false)
	x = x + (width/2)
	y = y + (height/2)
	y = y + 7 --Account for the mouse's height
	return x,y
end

function editingControl.register(name, prototype)
	prototype.default.__index = prototype.default
	prototype.name = name
	editingControl[name] = setmetatable(prototype, base)
end

-- Bind the EDF type to this shortcut even when callers cache several at once.
function editingControl.shortcut(name, prototype)
	local function create(_, info)
		info = info or {}
		info.type = name
		return prototype:create(info)
	end
	editingControl[name] = setmetatable({create = create}, {__index = prototype})
end
