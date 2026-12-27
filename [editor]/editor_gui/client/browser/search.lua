-- Each browser owns its timer and focus, even when both windows are open.
local function setupSearch(browser, filter)
	local gui = browser.gui
	local timer, editing, changing

	local function setText(text)
		changing = true
		guiSetText(gui.search, text)
		changing = false
	end

	function browser.cancelSearch()
		if timer and isTimer(timer) then killTimer(timer) end
		timer = nil
	end

	function browser.stopSearch()
		browser.cancelSearch()
		if editing then guiSetInputEnabled(false) end
		editing = false
	end

	function browser.searchChanged()
		if changing or not (browser.enabled or browser.showing) then return end
		local text = guiGetText(gui.search)
		if text == "Search..." then return end
		if filter then
			local cleaned = text:gsub(filter, "")
			if cleaned ~= text then setText(cleaned) end
		end
		browser.cancelSearch()
		timer = setTimer(function()
			timer = nil
			browser.prepareSearch()
		end, 250, 1)
	end

	function browser.searchClick()
		if source == gui.search then
			editing = true
			guiSetInputEnabled(true)
			if guiGetText(gui.search) == "Search..." then setText("") end
		elseif editing then
			editing = false
			guiSetInputEnabled(false)
			if guiGetText(gui.search) == "" then setText("Search...") end
		end
	end
end

local browser = GUIState.browser
local gui = browser.gui
setupSearch(browser, "[^%w^_^%s]")
setupSearch(GUIState.currentElements)

local function matches(item, query, number)
	if query == "" or item.name:lower():find(query) then return true end
	for _, keyword in ipairs(item.keywords) do
		if keyword:lower():find(query) then return true end
	end
	return number and string.find(tonumber(item.model), number)
end

function browser.prepareSearch(initialModel)
	browser.cancelSearch()
	if not browser.enabled then return end
	local query = guiGetText(gui.search)
	query = query == "Search..." and "" or query:lower()
	local number = tonumber(query)
	local rows, seen, selected = {}, {}, nil

	local function visit(group)
		for key, item in pairs(group) do
			if type(key) == "string" then
				visit(item)
			else
				local model = tonumber(item.model)
				if not seen[model] and matches(item, query, number) then
					seen[model] = true
					table.insert(rows, {item.name, item.model})
					if model == initialModel then selected = #rows end
				end
			end
		end
	end
	visit(browser.categories[gui.dropdown:getRow()])
	gui.list:setRows(rows)
	if selected then
		gui.list:setSelected(selected)
		gui.list:centre(selected)
	end
end
