local browser = GUIState.browser
local gui = browser.gui

function browser.gridlistSelect(row)
	local item = gui.list:getSelectedText()
	if not item then
		if isElement(browser.mainElement) then setElementAlpha(browser.mainElement, 0) end
		browser.setStatus("", "")
		return
	end
	local model = tonumber(item[2])
	browserSetElementModel(browser.elementType, model)
	browser.setStatus(row .. " / " .. gui.list.rowCount, item[1] .. " [" .. model .. "]")
	if not isCursorShowing() then
		if isElement(browser.mainElement) then enableElementLook(true, browser.mainElement) end
		removeEventHandler("onClientRender", root, rotateMesh)
	end
	if GUIState.tutorial.flags.callBack then tutorialNext() end
end

function browser.setDoublesided(button)
	if button == "left" and isElement(browser.mainElement) then
		setElementDoubleSided(browser.mainElement, guiCheckBoxGetSelected(gui.doubleside))
	end
end

function browser.toggleCursor()
	if GUIState.tutorial.flags.browserDisableCursor then return end
	if not browser.enabled then
		unbindControl("toggle_cursor", "down", browser.toggleCursor)
		return
	end
	if not gui.list:getSelectedText() then return end

	local showing = isCursorShowing()
	if not showing then
		editor_main.showCursor(true)
		disableElementLook(true)
		guiSetVisible(gui.window, true)
		browser.rotationStart = getTickCount() - (browser.rotationElapsed or 0)
		addEventHandler("onClientRender", root, rotateMesh)
		local model = tonumber(gui.list:getSelectedText()[2])
		browserSetElementModel(browser.elementType, model)
	else
		editor_main.showCursor(false)
		guiSetVisible(gui.window, false)
		if isElement(browser.mainElement) then
			enableElementLook(true, browser.mainElement, 270, -15)
		end
		removeEventHandler("onClientRender", root, rotateMesh)
	end
end
