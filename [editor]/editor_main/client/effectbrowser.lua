local editor = EditorState
local screenX, screenY = guiGetScreenSize()
local session, keyPressed
local remembered = "fire"
local x, y, z = 100, 100, 15000

local function positionCamera()
	local distance = session.distance
	setCameraMatrix(x, y-distance, z+distance*0.23, x, y, z+distance*0.09)
end

local function preview()
	local s = session
	if not s.options then return end
	local ok = editor.updateParticle(s, s.options, x, y, z, getWorkingDimension(), getWorkingInterior(), getTickCount())
	if ok ~= nil and ok ~= s.available then
		s.available = ok
		guiSetEnabled(s.place, ok)
		guiSetText(s.status, ok and s.options.effect or "Preview unavailable")
	end
end

local function choose(name)
	local s = session
	editor.stopParticle(s)
	s.options = name and {effect=name} or nil
	s.available = nil
	guiSetEnabled(s.place, false)
	guiSetText(s.status, name or "No matches")
	preview()
end

local function selectRow()
	local row = guiGridListGetSelectedItem(session.list)
	if row >= 0 then choose(guiGridListGetItemText(session.list, row, 1)) end
end

local function filter()
	local s = session
	local query = guiGetText(s.search):lower():gsub(" ", "_")
	local current = s.options and s.options.effect or remembered
	guiGridListClear(s.list)
	local selected
	for _, name in ipairs(s.names) do
		if name:lower():find(query, 1, true) then
			local row = guiGridListAddRow(s.list)
			guiGridListSetItemText(s.list, row, 1, name, false, false)
			if name == current then selected = row end
		end
	end
	if guiGridListGetRowCount(s.list) == 0 then return choose(nil) end
	guiGridListSetSelectedItem(s.list, selected or 0, 1)
	selectRow()
end

local function close(place)
	local s = session
	if not s or (place and not s.available) then return end
	session = nil
	removeEventHandler("onClientKey", root, keyPressed)
	killTimer(s.timer)
	editor.stopParticle(s)
	destroyElement(s.window)
	guiSetInputEnabled(s.input)
	showCursor(false)
	resume()
	if place then
		remembered = s.options.effect
		doCreateElement("editorEffect", s.resource, {effect=remembered}, true)
	end
end

keyPressed = function(key, down)
	if not session or not down then return end
	if key == "escape" then close(false)
	elseif key == "enter" or key == "num_enter" then close(true)
	else return end
	cancelEvent()
end

function editor.openEffectBrowser(resource, names)
	if session or editor.suspended or not names or #names == 0 then return false end
	if editor.selectedElement and not dropElement(true) then return false end
	if suspend(false, "effects") == false then return false end
	local s = {resource=resource, names=names, input=guiGetInputEnabled(), distance=8}
	session = s
	showCursor(true)
	guiSetInputEnabled(true)
	positionCamera()

	local w, h = math.min(310, math.floor(screenX*0.4)), math.min(590, screenY-48)
	local window = guiCreateWindow(screenX-w-18, (screenY-h)/2, w, h, "Particle effects", false)
	s.window = window
	guiWindowSetSizable(window, false)
	guiWindowSetMovable(window, false)
	guiCreateLabel(14, 31, 60, 22, "Search", false, window)
	s.search = guiCreateEdit(70, 27, w-84, 26, "", false, window)
	s.list = guiCreateGridList(12, 60, w-24, h-184, false, window)
	guiGridListAddColumn(s.list, "Effect", 0.88)
	guiGridListSetSortingEnabled(s.list, false)
	s.status = guiCreateLabel(15, h-118, w-30, 21, "", false, window)
	guiSetFont(s.status, "default-bold-small")
	local function button(left, top, width, label, callback)
		local widget = guiCreateButton(left, top, width, 30, label, false, window)
		addEventHandler("onClientGUIClick", widget, function(mouse)
			if mouse == "left" then callback() end
		end, false)
		return widget
	end
	local third = (w-36)/3
	button(12, h-92, third, "Zoom in", function()
		s.distance = math.max(1, s.distance/1.5)
		positionCamera()
	end)
	button(18+third, h-92, third, "Zoom out", function()
		s.distance = math.min(60, s.distance*1.5)
		positionCamera()
	end)
	button(24+third*2, h-92, third, "Replay", function()
		if s.options then choose(s.options.effect) end
	end)
	local half = (w-30)/2
	s.place = button(12, h-48, half, "Place", function() close(true) end)
	button(18+half, h-48, half, "Cancel", function() close(false) end)
	addEventHandler("onClientGUIChanged", s.search, filter, false)
	addEventHandler("onClientGUIClick", s.list, selectRow, false)
	addEventHandler("onClientGUIDoubleClick", s.list, function(mouse)
		if mouse == "left" and guiGridListGetSelectedItem(s.list) >= 0 then close(true) end
	end, false)
	filter()
	addEventHandler("onClientKey", root, keyPressed)
	s.timer = setTimer(preview, 250, 0)
	return true
end

addEventHandler("syncMapSettings", root, function(_, changed)
	if changed and session then close(false) end
end)
