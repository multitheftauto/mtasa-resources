local ui = GUIState.properties
local catalogue, state
local fields = {
	animBlock = "string", animName = "string", animDuration = "number", animBlend = "number",
	animLoop = "flag", animUpdatePosition = "flag", animInterruptible = "flag", animFreezeLastFrame = "flag",
	animSpeed = "number", animPose = "number",
}
ui.animationFields = fields

local function loadCatalogue()
	if catalogue then return catalogue end
	local xml = xmlLoadFile("client/browser/animations.xml")
	if not xml then return {} end
	catalogue = {}
	for _, group in ipairs(xmlNodeGetChildren(xml)) do
		local block = xmlNodeGetAttribute(group, "name")
		for _, node in ipairs(xmlNodeGetChildren(group)) do
			local name = xmlNodeGetAttribute(node, "name")
			catalogue[#catalogue + 1] = {block, name, (block .. " " .. name):lower()}
		end
	end
	xmlUnloadFile(xml)
	return catalogue
end

local function readValues(data, ped)
	local values = {}
	for key, kind in pairs(fields) do
		local value
		if ped then value = getElementData(ped, key, false)
		elseif ui.creation then value = ui.creation.parameters[key] end
		if value == nil or value == false then value = data[key].default end
		if kind == "number" then
			values[key] = tonumber(value) or tonumber(data[key].default)
		else
			values[key] = tostring(value or "")
		end
	end
	return values
end

local function cancelRetry()
	if state.retry and isTimer(state.retry) then killTimer(state.retry) end
	state.retry = nil
end

-- Loading an animation block can take several frames. A newer preview cancels this seek.
local function seek(ped, name, speed, pose, attempts)
	if not isElement(ped) then return end
	local ready = setPedAnimationSpeed(ped, name, speed)
	if pose >= 0 then ready = setPedAnimationProgress(ped, name, pose) and ready end
	if not ready and attempts > 0 then
		state.retry = setTimer(seek, 80, 1, ped, name, speed, pose, attempts - 1)
	end
end

local function preview(v, scrub, restoring)
	local ped = ui.element
	if not isElement(ped) then return true end
	cancelRetry()
	state.previewed = true
	if not v or v.animName == "" then
		state.playing = nil
		return setPedAnimation(ped, false)
	end
	local posed = v.animPose >= 0
	local last = state.playing
	-- Keep the editor handle in place even for animations with root motion.
	if not scrub or not last or last.animPose < 0 or last.animName ~= v.animName or last.animBlock ~= v.animBlock then
		if not setPedAnimation(ped, v.animBlock, v.animName, posed and -1 or v.animDuration,
			posed or v.animLoop == "true", restoring == true and not posed and v.animUpdatePosition == "true",
			not posed and v.animInterruptible == "true",
			posed or v.animFreezeLastFrame == "true", posed and 0 or v.animBlend) then return false end
	end
	state.playing = v
	seek(ped, v.animName, posed and 0 or v.animSpeed, v.animPose, 8)
	return true
end

function ui.previewPedAnimation()
	if state and state.values.animName ~= "" then preview(state.values) end
end

local function caption()
	local v = state.values
	local text = v.animName == "" and "None" or v.animBlock .. " / " .. v.animName
	if v.animPose >= 0 then text = text .. (" @ %.0f%%"):format(v.animPose * 100) end
	guiSetText(state.button, "Animation: " .. text)
end

local function destroyBrowser()
	if state.searchTimer and isTimer(state.searchTimer) then killTimer(state.searchTimer) end
	state.searchTimer = nil
	destroyElement(state.window)
end

local function closeBrowser(values)
	destroyBrowser()
	state.window = nil
	if values then
		state.values = values
		if state.check then guiCheckBoxSetSelected(state.check, true) end
		ui.setChanged(true)
		caption()
	end
	preview(state.values)
	guiSetVisible(ui.window, true)
	guiSetInputEnabled(true)
end

local function browse()
	if not state or state.window or not ui.open then return end
	local v = state.values
	local w, h = 448, math.min(566, GUIState.screenY - 16)
	local window = guiCreateWindow(8, (GUIState.screenY - h) / 2, w, h, "Ped animation", false)
	state.window = window
	guiWindowSetSizable(window, false)
	guiSetVisible(ui.window, false)

	local function label(x, y, width, text)
		return guiCreateLabel(x, y + 4, width, 22, text, false, window)
	end
	local function edit(x, y, width, text, limit)
		local input = guiCreateEdit(x, y, width, 24, tostring(text), false, window)
		guiEditSetMaxLength(input, limit)
		return input
	end
	local function check(x, y, width, text, selected)
		return guiCreateCheckBox(x, y, width, 23, text, selected, false, window)
	end
	local function button(x, width, text, action)
		local widget = guiCreateButton(x, h - 41, width, 29, text, false, window)
		addEventHandler("onClientGUIClick", widget, function(key)
			if key == "left" then action() end
		end, false)
	end

	label(12, 27, 60, "Search")
	local search = edit(70, 27, 366, "", 128)
	local y = h - 263
	local list = guiCreateGridList(12, 57, 424, y - 61, false, window)
	guiGridListSetSortingEnabled(list, false)
	guiGridListAddColumn(list, "Block", 0.36)
	guiGridListAddColumn(list, "Animation", 0.57)
	local function filter()
		local query = guiGetText(search):lower()
		guiGridListClear(list)
		for _, entry in ipairs(loadCatalogue()) do
			if entry[3]:find(query, 1, true) then
				local row = guiGridListAddRow(list)
				guiGridListSetItemText(list, row, 1, entry[1], false, false)
				guiGridListSetItemText(list, row, 2, entry[2], false, false)
			end
		end
	end
	filter()
	addEventHandler("onClientGUIChanged", search, function()
		if state.searchTimer and isTimer(state.searchTimer) then killTimer(state.searchTimer) end
		state.searchTimer = setTimer(filter, 120, 1)
	end, false)

	label(12, y, 45, "Block")
	local block = edit(55, y, 132, v.animBlock, 63)
	label(198, y, 46, "Name")
	local name = edit(245, y, 191, v.animName, 63)
	label(12, y + 32, 92, "Duration (ms)")
	local duration = edit(104, y + 32, 68, v.animDuration, 10)
	label(181, y + 32, 72, "Blend (ms)")
	local blend = edit(253, y + 32, 56, v.animBlend, 10)
	label(321, y + 32, 48, "Speed")
	local speed = edit(370, y + 32, 66, v.animSpeed, 10)
	local flags = {
		animLoop = check(12, y + 63, 176, "Loop", v.animLoop == "true"),
		animUpdatePosition = check(210, y + 63, 218, "Update position", v.animUpdatePosition == "true"),
		animInterruptible = check(12, y + 87, 176, "Interruptible", v.animInterruptible == "true"),
		animFreezeLastFrame = check(210, y + 87, 218, "Freeze last frame", v.animFreezeLastFrame == "true"),
	}
	local pose = check(12, y + 119, 98, "Hold pose", v.animPose >= 0)
	local slider = guiCreateScrollBar(115, y + 122, 265, 18, true, false, window)
	guiScrollBarSetScrollPosition(slider, math.max(0, v.animPose * 100))
	local percent = label(392, y + 118, 48, guiScrollBarGetScrollPosition(slider) .. "%")
	label(12, y + 148, 425, "Duration -1 plays indefinitely. Drag the slider to hold a frame.")
	local status = label(12, y + 174, 425, "")
	guiLabelSetColor(status, 255, 202, 103)

	local function read()
		local values = {
			animBlock = guiGetText(block), animName = guiGetText(name),
			animDuration = tonumber(guiGetText(duration)), animBlend = tonumber(guiGetText(blend)),
			animSpeed = tonumber(guiGetText(speed)),
			animPose = guiCheckBoxGetSelected(pose) and guiScrollBarGetScrollPosition(slider) / 100 or -1,
		}
		for key, widget in pairs(flags) do values[key] = tostring(guiCheckBoxGetSelected(widget)) end
		local time, fade, rate = values.animDuration, values.animBlend, values.animSpeed
		local message
		if #values.animBlock > 63 or #values.animName > 63 then
			message = "Use at most 63 bytes per animation block or name."
		elseif not values.animBlock:find("%S") or not values.animName:find("%S") then
			message = "Choose an animation or enter a block and name."
		elseif not time or time < -1 or time > 2147483647 or time % 1 ~= 0 then
			message = "Enter a whole duration in milliseconds, or -1."
		elseif not fade or fade < 0 or fade > 2147483647 or fade % 1 ~= 0 then
			message = "Enter a non-negative whole blend time."
		elseif not rate or rate <= 0 or rate > 100 then
			message = "Speed must be above 0 and at most 100."
		end
		guiSetText(status, message or "")
		if not message then return values end
	end
	local function play(scrub)
		local values = read()
		if values and not preview(values, scrub) then
			guiSetText(status, "Cannot preview this animation. Check the block and name.")
		end
	end
	addEventHandler("onClientGUIClick", list, function()
		local row = guiGridListGetSelectedItem(list)
		if row == -1 then return end
		guiSetText(block, guiGridListGetItemText(list, row, 1))
		guiSetText(name, guiGridListGetItemText(list, row, 2))
		play()
	end, false)
	addEventHandler("onClientGUIScroll", slider, function()
		guiSetText(percent, guiScrollBarGetScrollPosition(slider) .. "%")
		guiCheckBoxSetSelected(pose, true)
		play(true)
	end, false)
	addEventHandler("onClientGUIClick", pose, function() play() end, false)
	button(12, 71, "Play", function()
		guiCheckBoxSetSelected(pose, false)
		play()
	end)
	button(89, 71, "Stop", function() preview(nil) end)
	button(166, 71, "Clear", function() closeBrowser(state.defaults) end)
	button(270, 79, "OK", function()
		local values = read()
		if values then closeBrowser(values) end
	end)
	button(355, 81, "Cancel", function() closeBrowser() end)
end

function ui.addAnimation(y, data)
	local values = readValues(data, ui.element)
	state = {values = values, original = values, defaults = {}}
	for key in pairs(fields) do state.defaults[key] = data[key].default or "" end
	if ui.bulk then
		state.check = guiCreateCheckBox(10, y, 26, 24, "", false, false, ui.pane)
	end
	local x = ui.bulk and 36 or 10
	state.button = guiCreateButton(x, y, 290 - x, 24, "", false, ui.pane)
	caption()
	if ui.bulk then
		for i = 2, #ui.bulk.elements do
			if not ui.equalValues(values, readValues(data, ui.bulk.elements[i])) then
				guiSetText(state.button, "Animation: Mixed (preview first ped)")
				break
			end
		end
	end
	addEventHandler("onClientGUIClick", state.button, browse, false)
end

function ui.writeAnimation(values, previous, copy)
	if not state or (state.check and not guiCheckBoxGetSelected(state.check)) then return end
	if not copy and not state.check and state.values == state.original then return end
	for key, value in pairs(state.values) do
		if not previous or value ~= state.original[key] then
			values[key] = value
			if previous then previous[key] = state.original[key] end
		end
	end
end

function ui.clearAnimation()
	if not state then return end
	if state.previewed then
		preview(state.original, false, true)
		if state.retry then
			-- The dialog is closing. Retry against live data, never a stale preview.
			triggerEvent("editor:pedPlayback", getResourceRootElement(editor_main.res), ui.element)
		end
	end
	cancelRetry()
	if state.window then destroyBrowser() end
	if state.check then destroyElement(state.check) end
	destroyElement(state.button)
	state = nil
end
