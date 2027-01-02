local ui = GUIState.properties
local banks = GUIState.soundBanks
local session, preview
local remembered = {container = "script", bankId = 167, soundId = 51}

-- Only seed new elements. Existing maps may omit fields equal to the EDF defaults.
function ui.seedSound(parameters)
	for key, value in pairs(remembered) do
		if parameters[key] == nil then parameters[key] = value end
	end
end

function ui.validSoundSpeed(speed)
	return speed and speed > 0 and speed < math.huge
end
local containers = {"genrl", "feet", "pain_a", "script", "spc_ea", "spc_fa", "spc_ga", "spc_na", "spc_pa"}

function ui.stopSoundPreview()
	if isElement(preview) then stopSound(preview) end
	preview = nil
end

function ui.soundPath(value)
	return (value or ""):match("^%s*(.-)%s*$")
end

function ui.playSoundPreview(container, bank, id, looped, volume, speed, path)
	ui.stopSoundPreview()
	if path and path ~= "" then
		preview = playSound(path, looped)
	else
		preview = playSFX(container, bank, id, looped)
	end
	if not preview then return false end
	setSoundVolume(preview, volume)
	setSoundSpeed(preview, speed)
	return true
end

local function selectRow(grid, row)
	guiGridListSetSelectedItem(grid, row, 1)
	local count = guiGridListGetRowCount(grid)
	guiGridListSetVerticalScrollPosition(grid, 100 * row / math.max(1, count - 1))
end

local function audition(s)
	if not s.id and s.path == "" then return end
	local ok = ui.playSoundPreview(s.container, s.bank, s.id, s.looped, s.volume, s.speed, s.path)
	local text = s.path ~= "" and "File or URL" or ("%s / Bank %d / Sound %d"):format(s.container, s.bank, s.id)
	guiSetText(s.status, ok and text or text .. "   -   Audio unavailable")
	guiLabelSetColor(s.status, 255, ok and 220 or 120, 90)
end

local function chooseBank(s, bank, id)
	ui.stopSoundPreview()
	guiGridListClear(s.sounds)
	s.bank, s.id = bank, nil
	local entry = bank and banks[s.container][bank + 1]
	guiSetEnabled(s.use, entry ~= nil or s.path ~= "")
	if not entry then
		guiSetText(s.description, "No matching banks")
		guiSetText(s.status, "")
		return
	end
	guiSetText(s.description, (entry.desc:gsub("\n+", " ")))
	for i = 0, entry.num - 1 do
		guiGridListSetItemText(s.sounds, guiGridListAddRow(s.sounds), 1, tostring(i), false, true)
	end
	s.id = id and id >= 0 and id < entry.num and id or 0
	selectRow(s.sounds, s.id)
	guiSetText(s.status, "Press Replay to preview")
end

local function listBanks(s, bank, id)
	local query = guiGetText(s.search):lower()
	guiGridListClear(s.banks)
	local selected
	for index, entry in ipairs(banks[s.container]) do
		local number = tostring(index - 1)
		if number:find(query, 1, true) or entry.desc:lower():find(query, 1, true) then
			local row = guiGridListAddRow(s.banks)
			guiGridListSetItemText(s.banks, row, 1, number, false, true)
			guiGridListSetItemText(s.banks, row, 2, entry.desc:match("^[^\n]*"), false, false)
			guiGridListSetItemText(s.banks, row, 3, tostring(entry.num), false, true)
			if index - 1 == bank then selected = row end
		end
	end
	if selected then
		selectRow(s.banks, selected)
		chooseBank(s, bank, id)
	else
		chooseBank(s, nil)
		if guiGridListGetRowCount(s.banks) > 0 then guiSetText(s.description, "Select a bank to hear its sounds.") end
	end
end

local function close(use)
	local s = session
	if not s or (use and not s.id and s.path == "") then return end
	if use and not ui.validSoundSpeed(tonumber(guiGetText(s.speedEdit))) then
		return outputMessage("Enter a sound speed greater than zero.", 255, 180, 0)
	end
	session = nil
	removeEventHandler("onClientKey", root, s.key)
	ui.stopSoundPreview()
	destroyElement(s.window)
	if not ui.open then return end
	if use then
		if s.path == "" then
			remembered = {container = s.container, bankId = s.bank, soundId = s.id}
			s.field("container"):setValue(s.container)
			s.field("bankId"):setValue(s.bank)
			s.field("soundId"):setValue(s.id)
		end
		s.field("url"):setValue(s.path)
		s.field("volume"):setValue(s.volume)
		s.field("looped"):setValue(tostring(s.looped))
		s.field("speed"):setValue(s.speed)
	end
	guiSetVisible(ui.window, true)
	guiSetInputEnabled(true)
end

function ui.closeSoundBrowser()
	close(false)
	ui.stopSoundPreview()
end

function ui.openSoundBrowser(field)
	if session or not ui.open or ui.bulk or ui.elementType ~= "editorSound" then return end
	local s = {field = field, path = ui.soundPath(field("url"):getValue()), container = field("container"):getValue(),
		looped = field("looped"):getValue() == "true", volume = field("volume"):getValue() or 1}
	local speed = field("speed"):getValue()
	s.speed = ui.validSoundSpeed(speed) and speed or 1
	session = s
	guiSetVisible(ui.window, false)
	local w, h = math.min(860, GUIState.screenX - 24), math.min(560, GUIState.screenY - 24)
	local window = guiCreateWindow((GUIState.screenX-w)/2, (GUIState.screenY-h)/2, w, h, "Browse 3D sounds", false)
	s.window = window
	guiWindowSetSizable(window, false)
	local function grid(x, width, columns)
		local list = guiCreateGridList(x, 65, width, h-234, false, window)
		guiGridListSetSortingEnabled(list, false)
		for _, column in ipairs(columns) do guiGridListAddColumn(list, column[1], column[2]) end
		return list
	end
	local function button(x, width, title, action)
		local b = guiCreateButton(x, h-43, width, 30, title, false, window)
		addEventHandler("onClientGUIClick", b, function(key)
			if key == "left" then action() end
		end, false)
		return b
	end
	guiCreateLabel(15, 35, 108, 22, "Search banks", false, window)
	s.search = guiCreateEdit(124, 29, w-245, 27, "", false, window)
	guiCreateLabel(w-112, 35, 105, 22, "Up / Down: ID", false, window)
	s.containers = grid(12, 106, {{"Container", 0.94}})
	s.banks = grid(124, w-245, {{"Bank", 0.14}, {"Description", 0.64}, {"Sounds", 0.19}})
	s.sounds = grid(w-115, 103, {{"Sound ID", 0.94}})
	s.description = guiCreateLabel(16, h-162, w-32, 49, "", false, window)
	guiLabelSetHorizontalAlign(s.description, "left", true)
	guiCreateLabel(16, h-106, 100, 22, "File or URL", false, window)
	local pathEdit = guiCreateEdit(124, h-112, w-136, 26, s.path, false, window)
	guiEditSetMaxLength(pathEdit, 2048)
	addEventHandler("onClientGUIChanged", pathEdit, function()
		ui.stopSoundPreview()
		s.path = ui.soundPath(guiGetText(pathEdit))
		guiSetEnabled(s.use, s.path ~= "" or s.id ~= nil)
		guiSetText(s.status, s.path ~= "" and "Press Replay to preview" or "")
	end, false)
	local function selectSFX()
		if s.path ~= "" then
			s.path = ""
			guiSetText(pathEdit, "")
		end
	end

	s.status = guiCreateLabel(16, h-71, w-389, 22, "", false, window)
	local function volumeText()
		return ("Volume %d%%"):format(math.floor(s.volume * 100 + 0.5))
	end
	local volumeLabel = guiCreateLabel(w-364, h-71, 95, 22, volumeText(), false, window)
	local volumeBar = guiCreateScrollBar(w-270, h-70, 110, 17, true, false, window)
	guiScrollBarSetScrollPosition(volumeBar, s.volume * 100)
	addEventHandler("onClientGUIScroll", volumeBar, function()
		s.volume = guiScrollBarGetScrollPosition(volumeBar) / 100
		guiSetText(volumeLabel, volumeText())
		if isElement(preview) then setSoundVolume(preview, s.volume) end
	end, false)
	guiCreateLabel(w-148, h-71, 67, 22, "Speed (x)", false, window)
	s.speedEdit = guiCreateEdit(w-82, h-76, 70, 25, tostring(s.speed), false, window)
	guiEditSetMaxLength(s.speedEdit, 10)
	addEventHandler("onClientGUIChanged", s.speedEdit, function()
		local value = tonumber(guiGetText(s.speedEdit))
		if not ui.validSoundSpeed(value) then return end
		s.speed = value
		if isElement(preview) then setSoundSpeed(preview, value) end
	end, false)
	guiSetFont(s.status, "default-bold-small")
	button(12, 94, "Replay", function() audition(s) end)
	button(112, 82, "Stop", ui.stopSoundPreview)
	local looped = guiCreateCheckBox(208, h-43, 92, 30, "Looped", s.looped, false, window)
	addEventHandler("onClientGUIClick", looped, function(mouseButton)
		if mouseButton ~= "left" then return end
		s.looped = guiCheckBoxGetSelected(looped)
		if isElement(preview) then audition(s) end
	end, false)
	s.use = button(w-238, 120, "Use sound", function() close(true) end)
	button(w-112, 100, "Cancel", function() close(false) end)

	for _, name in ipairs(containers) do
		local row = guiGridListAddRow(s.containers)
		guiGridListSetItemText(s.containers, row, 1, name, false, false)
		if name == s.container then guiGridListSetSelectedItem(s.containers, row, 1) end
	end
	addEventHandler("onClientGUIChanged", s.search, function() listBanks(s) end, false)
	addEventHandler("onClientGUIClick", s.containers, function()
		local name = containers[guiGridListGetSelectedItem(s.containers) + 1]
		if not name then return end
		selectSFX()
		s.container = name
		guiSetText(s.search, "")
		listBanks(s, 0, 0)
		audition(s)
	end, false)
	addEventHandler("onClientGUIClick", s.banks, function()
		local row = guiGridListGetSelectedItem(s.banks)
		if row >= 0 then
			selectSFX()
			chooseBank(s, tonumber(guiGridListGetItemText(s.banks, row, 1)))
			audition(s)
		end
	end, false)
	addEventHandler("onClientGUIClick", s.sounds, function()
		local row = guiGridListGetSelectedItem(s.sounds)
		if row < 0 then return end
		selectSFX()
		s.id = row
		audition(s)
	end, false)
	addEventHandler("onClientGUIDoubleClick", s.sounds, function()
		if guiGridListGetSelectedItem(s.sounds) >= 0 then close(true) end
	end, false)
	s.key = function(key, down)
		if not down then return end
		if key == "escape" then close(false)
		elseif key == "enter" or key == "num_enter" then close(true)
		elseif s.path == "" and s.id and (key == "arrow_u" or key == "arrow_d") then
			local id = s.id + (key == "arrow_u" and -1 or 1)
			if id >= 0 and id < guiGridListGetRowCount(s.sounds) then
				s.id = id
				selectRow(s.sounds, id)
				audition(s)
			end
		else return end
		cancelEvent()
	end
	addEventHandler("onClientKey", root, s.key)
	listBanks(s, field("bankId"):getValue(), field("soundId"):getValue())
end
