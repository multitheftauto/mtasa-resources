-- Each browser owns its timer and focus, even when both windows are open.
local function setupSearch(browser, filter)
	local gui = browser.gui
	local timer, editing, changing

	function browser.setCategories(parent, width, labels, selected)
		if gui.dropdown then gui.dropdown:destroy() end
		gui.dropdown = editingControl.dropdown:create{
			x = 12, y = 25, width = width, height = 20, dropWidth = width, dropHeight = 200,
			relative = false, parent = parent, rows = labels,
		}
		gui.dropdown:setValue(selected)
		addEventHandler("onClientDropDownSelect", gui.dropdown.GUI.gridlist, function()
			browser.prepareSearch()
		end, false)
	end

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
		if changing or not (browser.session or browser.showing) then return end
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

function browser.prepareSearch(initialModel)
	browser.cancelSearch()
	if not browser.session then return end
	local query = guiGetText(gui.search)
	query = query == "Search..." and "" or query:lower()
	local number = tonumber(query)
	local rows, seen, selected = {}, {}, nil
	for _, item in ipairs(browser.categories[gui.dropdown:getRow()]) do
		local model = tonumber(item[2])
		if not seen[model] and (query == "" or item.search:find(query, 1, true)
			or (number and string.find(model, number, 1, true))) then
			seen[model] = true
			rows[#rows + 1] = item
			if model == initialModel then selected = #rows end
		end
	end
	gui.list:setRows(rows)
	if selected then
		gui.list:setSelected(selected)
		gui.list:centre(selected)
	end
end
