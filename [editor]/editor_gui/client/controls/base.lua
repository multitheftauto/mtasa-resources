addEvent "onClientGUIMouseDown"
addEvent "onClientDropDownSelect"
addEvent "onClientDropDownOpen"

addEvent "onClientControlBrowserLaunch"
addEvent "onClientControlBrowserClose"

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

local base = {}
base.__index = base

function base:create(info)
	info = info or {}
	if not getmetatable(info) then setmetatable(info, self.default) end
	local control = setmetatable({
		GUI = {}, WGUI = {}, children = {}, handlers = {}, changeHandlers = {},
		datafield = info.datafield, label = info.label,
	}, {__index = self})
	return control:constructor(info)
end

function base:getLabel()
	return self.label
end

function base:getDataField()
	return self.datafield
end

function base:destroy()
	for _, handler in ipairs(self.handlers) do removeEventHandler(unpack(handler)) end
	for _, child in pairs(self.children) do child:destroy() end
	destroyElementsInTable(self.GUI)
	destroyElementsInTable(self.WGUI)
	setmetatable(self, nil)
end

function base:addChangeHandler(handler)
	assert(handler, "Missing change handler")
	table.insert(self.changeHandlers, handler)
end

function base:callChangeHandlers()
	for _, handler in ipairs(self.changeHandlers) do handler(self) end
end

function base:addHandler(event, element, handler, propagate)
	assert(handler, "Missing event handler")
	local function dispatch(...) handler(self, ...) end
	element = element or root
	addEventHandler(event, element, dispatch, propagate == true)
	table.insert(self.handlers, {event, element, dispatch})
	return #self.handlers
end

function base:removeHandler(index)
	local handler = table.remove(self.handlers, index or #self.handlers)
	return handler and removeEventHandler(unpack(handler)) or false
end

function base:screenPosition(element)
	local x, y = guiGetPosition(element, false)
	local parent = getElementParent(element)
	while parent and getElementType(parent) ~= "guiroot" do
		local px, py = guiGetPosition(parent, false)
		x, y = x + px, y + py
		if getElementType(parent) == "gui-window" then y = y + 20 end
		parent = getElementParent(parent)
	end
	local width, height = guiGetSize(element, false)
	return x + width / 2, y + height / 2 + 7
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
