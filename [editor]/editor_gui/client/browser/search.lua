local browser = GUIState.browser
local gui = browser.gui

local timer
local changingText = false

function browser.cancelSearch()
	if timer and isTimer(timer) then killTimer(timer) end
	timer = nil
end

function browser.prepareSearch(initialModel)
	browser.cancelSearch()
	if not browser.enabled then return end
	local query = guiGetText(gui.search)
	local category = browser.categories[gui.dropdown:getRow()]
	local results = elementSearch(category, query == "Search..." and "" or query)
	local rows, selected = {}, nil
	for i, item in ipairs(results) do
		rows[i] = {item.name, item.model}
		if initialModel and tonumber(item.model) == initialModel then selected = i end
	end
	gui.list:setRows(rows)
	if selected then
		gui.list:setSelected(selected)
		gui.list:centre(selected)
	end
end

local function setSearchText(text)
	changingText = true
	guiSetText(gui.search, text)
	changingText = false
end

function browser.searchChanged()
	if changingText or not browser.enabled then return end
	local text = guiGetText(gui.search)
	if text == "Search..." then return end
	local cleaned = text:gsub("[^%w^_^%s]", "")
	if cleaned ~= text then setSearchText(cleaned) end
	browser.cancelSearch()
	timer = setTimer(function()
		timer = nil
		browser.prepareSearch()
	end, 250, 1)
end

function browser.searchClick()
	if source == gui.search then
		if guiGetText(gui.search) == "Search..." then setSearchText("") end
		guiSetInputEnabled(true)
	else
		if guiGetText(gui.search) == "" then setSearchText("Search...") end
		guiSetInputEnabled(false)
	end
end
