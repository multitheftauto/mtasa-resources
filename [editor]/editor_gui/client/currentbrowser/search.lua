local browser = GUIState.currentElements
local gui = browser.gui

local timer
local editing = false
local changingPlaceholder = false

local function setPlaceholder(text)
	changingPlaceholder = true
	guiSetText(gui.search, text)
	changingPlaceholder = false
end

function browser.stopSearch()
	if isTimer(timer) then killTimer(timer) end
	if editing then guiSetInputEnabled(false) end
	editing = false
end

function browser.searchChanged()
	if changingPlaceholder or not browser.showing then return end
	if isTimer(timer) then killTimer(timer) end
	timer = setTimer(browser.prepareSearch, 250, 1)
end

function browser.searchClick()
	if source == gui.search then
		editing = true
		guiSetInputEnabled(true)
		if guiGetText(gui.search) == "Search..." then setPlaceholder("") end
	elseif editing then
		editing = false
		guiSetInputEnabled(false)
		if guiGetText(gui.search) == "" then setPlaceholder("Search...") end
	end
end
