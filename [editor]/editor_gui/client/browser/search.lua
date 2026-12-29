-- Each browser owns its timer and focus, even when both windows are open.
local function setupSearch(browser)
	local gui = browser.gui
	local timer, editing, changing

	function browser.setCategories(parent, width, labels, selected)
		if gui.dropdown then gui.dropdown:destroy() end
		gui.dropdown = editingControl.dropdown:create{
			x = 12, y = 25, width = width, height = 20, dropWidth = width, dropHeight = 200,
			relative = false, parent = parent, rows = labels, value = selected,
		}
		gui.dropdown:addChangeHandler(function() browser.prepareSearch() end)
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

	function browser.flushSearch()
		if timer then browser.prepareSearch() end
	end

	function browser.stopSearch()
		browser.cancelSearch()
		if editing then guiSetInputEnabled(false) end
		editing = false
	end

	local function refresh()
		timer = nil
		browser.prepareSearch()
	end

	-- A group create/delete can emit hundreds of events in the same frame.
	function browser.queueRefresh()
		if not timer then timer = setTimer(refresh, 50, 1) end
	end

	function browser.searchChanged()
		if changing or not (browser.session or browser.showing) then return end
		local text = guiGetText(gui.search)
		if text == "Search..." then return end
		browser.cancelSearch()
		timer = setTimer(refresh, 250, 1)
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
setupSearch(browser)
setupSearch(GUIState.currentElements)

function browser.prepareSearch(initialModel)
	browser.cancelSearch()
	if not browser.session then return end
	local query = guiGetText(gui.search)
	query = query == "Search..." and "" or query:lower()
	local rows, seen, selected = {}, {}, nil
	for _, item in ipairs(browser.categories[gui.dropdown:getRow()]) do
		local model = tonumber(item[2])
		if model and not seen[model] and (query == "" or item.search:find(query, 1, true)
			or tostring(item[2]):find(query, 1, true)) then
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
