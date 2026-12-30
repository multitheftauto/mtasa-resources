local ui = GUIState.properties
local button, window, cleanup

local function list(x, title)
	local grid = guiCreateGridList(x, 62, 193, 178, false, window)
	guiGridListAddColumn(grid, title, 0.89)
	guiGridListSetSortingEnabled(grid, false)
	return grid
end

local function row(grid, text)
	guiGridListSetItemText(grid, guiGridListAddRow(grid), 1, text, false, false)
end

local function selected(grid)
	local index = guiGridListGetSelectedItem(grid)
	if index >= 0 then return guiGridListGetItemText(grid, index, 1) end
end

local function names(model)
	local result = {}
	for _, name in ipairs(engineGetModelTextureNames(tostring(model)) or {}) do
		if name ~= "" and not name:find("[*?]") then result[#result + 1] = name end
	end
	table.sort(result)
	return result
end

local function thumbnail(model, name)
	if not name then return end
	local ok, images = pcall(engineGetModelTextures, model, name)
	if not ok or not images then return end
	for key, image in pairs(images) do
		if key ~= name then destroyElement(image) end
	end
	return images[name]
end

local function open(object)
	if window or not isElement(object) then return end
	local model = getElementModel(object)
	local edit = ui.textureEdit
	if edit and edit.model ~= model then
		ui.textureEdit, edit = nil, nil
		triggerEvent("editor:previewTextures", object)
	end
	edit = edit or {model = model, patch = {}}
	local data = getElementData(object, "textureReplacements", false)
	local entries = data and data ~= "-" and fromJSON(data) or {}
	if type(entries) ~= "table" or edit.clear then entries = {} end
	for name, value in pairs(edit.patch) do entries[name] = value or nil end

	guiSetVisible(ui.window, false)
	window = guiCreateWindow(8, 6, 610, 470, "Object textures  /  " .. model, false)
	guiWindowSetSizable(window, false)
	local targets = list(10, "Original texture")
	local models = list(208, "Source model")
	local sources = list(406, "Source texture")
	local highlight = guiCreateCheckBox(12, 31, 188, 24, "Highlight on object", false, false, window)
	local search = guiCreateEdit(208, 31, 193, 25, "", false, window)
	local filter = guiCreateEdit(406, 31, 193, 25, "", false, window)
	local status = guiCreateLabel(208, 254, 193, 104, "", false, window)
	guiLabelSetHorizontalAlign(status, "center", true)
	local matching = guiCreateCheckBox(12, 371, 580, 23, "Apply these changes to all editable objects of model " .. model, edit.matching or false, false, window)
	local function action(x, y, title, callback)
		local widget = guiCreateButton(x, y, 141, 26, title, false, window)
		addEventHandler("onClientGUIClick", widget, callback, false)
	end

	local donor, original, replacement, marker, marked
	local function draw()
		local x, y = guiGetPosition(window, false)
		if original then dxDrawImage(x + 49, y + 246, 116, 116, original, 0, 0, 0, -1, true) end
		if replacement then dxDrawImage(x + 444, y + 246, 116, 116, replacement, 0, 0, 0, -1, true) end
	end
	local function unmark()
		if marked and isElement(object) then engineRemoveShaderFromWorldTexture(marker, marked, object) end
		marked = nil
	end
	local function showTarget()
		unmark()
		local name = selected(targets)
		if original then destroyElement(original) end
		original = thumbnail(model, name)
		local entry = entries[name]
		local current = type(entry) == "table" and (tostring(entry[1]) .. " / " .. tostring(entry[2])) or "Original"
		guiSetText(status, "Current replacement\n" .. current .. "\n\nSearch by model ID or name, then filter its textures.")
		if name and guiCheckBoxGetSelected(highlight) then
			marker = marker or dxCreateShader([[
				technique highlight { pass P0 {
					TextureFactor = 0xFFFF4080;
					ColorOp[0] = SelectArg1;
					ColorArg1[0] = TFactor;
				} }
			]], 100)
			if marker and engineApplyShaderToWorldTexture(marker, name, object) then marked = name end
		end
	end
	local function showSource()
		if replacement then destroyElement(replacement) end
		replacement = thumbnail(donor, selected(sources))
	end
	local sourceNames = {}
	local function filterTextures()
		local query = guiGetText(filter):lower()
		guiGridListClear(sources)
		for _, name in ipairs(sourceNames) do
			if name:lower():find(query, 1, true) then row(sources, name) end
		end
		if guiGridListGetRowCount(sources) > 0 then guiGridListSetSelectedItem(sources, 0, 1) end
		showSource()
	end
	local function chooseModel()
		donor = tonumber((selected(models) or ""):match("^%d+"))
		sourceNames = donor and names(donor) or {}
		filterTextures()
	end
	local catalog = GUIState.browser.objectSearch()
	local function searchModels()
		guiGridListClear(models)
		guiGridListSetColumnTitle(models, 1, "Source model")
		local query = guiGetText(search):lower()
		local exact = tonumber(query)
		local count = 0
		local function add(id, text)
			row(models, id .. "  " .. text:match("^[^,]*"))
			count = count + 1
		end
		if exact and catalog[exact] then add(exact, catalog[exact]) end
		for id, text in pairs(catalog) do
			if id ~= exact and (tostring(id):find(query, 1, true) or text:find(query, 1, true)) then
				add(id, text)
				if count >= 200 then
					guiGridListSetColumnTitle(models, 1, "First 200 - refine search")
					break
				end
			end
		end
		if exact and catalog[exact] then guiGridListSetSelectedItem(models, 0, 1) end
		chooseModel()
	end
	local targetNames = names(model)
	for _, name in ipairs(targetNames) do row(targets, name) end
	if #targetNames > 0 then guiGridListSetSelectedItem(targets, 0, 1) end
	showTarget()
	guiSetText(search, tostring(model))
	searchModels()
	addEventHandler("onClientGUIChanged", search, searchModels, false)
	addEventHandler("onClientGUIChanged", filter, filterTextures, false)
	addEventHandler("onClientGUIClick", models, chooseModel, false)
	addEventHandler("onClientGUIClick", sources, showSource, false)
	addEventHandler("onClientGUIClick", targets, showTarget, false)
	addEventHandler("onClientGUIClick", highlight, showTarget, false)
	addEventHandler("onClientRender", root, draw)

	local function change(all, reset)
		local name, sourceName = selected(targets), selected(sources)
		if not all and not name then return outputMessage("Select an original texture.", 255, 128, 0) end
		if not reset and not replacement then return outputMessage("Select a source texture.", 255, 128, 0) end
		if all and reset then
			edit.clear, edit.patch, entries = true, {}, {}
		else
			for _, target in ipairs(all and targetNames or {name}) do
				local value = not reset and {donor, sourceName} or false
				edit.patch[target], entries[target] = value, value or nil
			end
		end
		ui.textureEdit = edit
		edit.matching = guiCheckBoxGetSelected(matching)
		guiCheckBoxSetSelected(highlight, false)
		showTarget()
		if not triggerEvent("editor:previewTextures", object, next(entries) and toJSON(entries, true) or "-") then
			outputMessage("Could not preview all textures. Check shader support or choose another texture.", 255, 128, 0)
		end
		ui.setChanged(true)
	end
	action(12, 398, "Replace", function() change(false, false) end)
	action(160, 398, "Replace all", function() change(true, false) end)
	action(308, 398, "Reset", function() change(false, true) end)
	action(456, 398, "Reset all", function() change(true, true) end)
	cleanup = function()
		edit.matching = guiCheckBoxGetSelected(matching)
		removeEventHandler("onClientRender", root, draw)
		unmark()
		if marker then destroyElement(marker) end
		if original then destroyElement(original) end
		if replacement then destroyElement(replacement) end
		destroyElement(window)
		window, cleanup = nil, nil
	end
	guiCreateLabel(12, 437, 430, 20, "Use OK or Cancel in Properties to finish editing.", false, window)
	action(456, 431, "Back to properties", function()
		cleanup()
		guiSetVisible(ui.window, true)
	end)
end

function ui.addTextures(object, y)
	local options = ui.fieldOptions(y)
	button = guiCreateButton(10, y, options.x + options.width - 10, 23, "Textures...", false, ui.pane)
	addEventHandler("onClientGUIClick", button, function() open(object) end, false)
end

function ui.clearTextures()
	if cleanup then cleanup() end
	if button then destroyElement(button) end
	if ui.textureEdit and isElement(ui.element) then triggerEvent("editor:previewTextures", ui.element) end
	button, ui.textureEdit = nil, nil
end
