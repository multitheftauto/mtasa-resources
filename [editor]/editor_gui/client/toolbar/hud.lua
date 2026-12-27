local toolbar = GUIState.toolbar
local browser = GUIState.currentElements.gui
local restoreBrowser = false

function toggleHUDShowing()
	setGUIShowing(not toolbar.visible)
	setPlayerHudComponentVisible("radar", toolbar.visible)
	showChat(toolbar.visible)
end

function setGUIShowing(state)
	local changed = toolbar.visible ~= state
	toolbar.visible = state
	if not toolbar.selected then return end

	for icon in pairs(toolbar.icons) do
		local item = toolbar.elementIcons[icon]
		guiSetVisible(icon, state and (not item or item.resource == toolbar.resource))
	end
	guiSetVisible(toolbar.selectedResourceText, state)
	guiSetVisible(toolbar.selectedResourceShadow, state)
	if not state then
		hideHighlighter()
		if changed then
			restoreBrowser = guiGetVisible(browser.browser)
			closeCurrentBrowser()
		end
	elseif changed and restoreBrowser then
		restoreBrowser = false
		showCurrentBrowser(false, false, false, false, false, true)
	end
end

function setHUDAlpha(level)
	if not level then return false end
	toolbar.alpha = level
	if not toolbar.selected then return true end
	local success = true
	for icon in pairs(toolbar.icons) do
		if not guiSetAlpha(icon, level) then success = false end
	end
	guiSetAlpha(toolbar.selected, level)
	guiSetAlpha(toolbar.selectedResourceText, level)
	guiSetAlpha(toolbar.selectedResourceShadow, level)
	return success
end

addEvent("onFreecamMode")
addEvent("onCursorMode")
addEventHandler("onFreecamMode", root, function()
	setHUDAlpha(0.2)
	if toolbar.selected then hideHighlighter() end
end)
addEventHandler("onCursorMode", root, function() setHUDAlpha(1) end)
