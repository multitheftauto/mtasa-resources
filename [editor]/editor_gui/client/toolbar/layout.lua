local toolbar = GUIState.toolbar
local layout = GUIState.layout
local primary = {"new", "open", "save", "save as", "options", "undo", "redo", "locations"}
local secondary = {"current elements", "map settings", "definitions", "test"}

function toolbar.offset(align, width)
	local remaining = GUIState.screenX - width
	if align == "left" then return 0 end
	if align == "right" then return remaining end
	return remaining / 2
end

function toolbar.addIcon(x, y, path, data)
	local size = layout.iconSize
	local icon = path and guiCreateStaticImage(x, y, size, size, path, false)
	if not icon then
		icon = guiCreateStaticImage(x, y, size, size, "client/images/elementmenu/generic.png", false)
	end
	toolbar.icons[icon] = data
	addEventHandler("onClientGUIMouseDown", icon, buttonClicked, false)
	guiSetAlpha(icon, toolbar.alpha)
	guiSetVisible(icon, toolbar.visible)
	return icon
end

local function addGroup(names, kind, directory, x)
	for _, name in ipairs(names) do
		local path = "client/images/topmenu/" .. directory .. name:gsub(" ", "_") .. ".png"
		toolbar.addIcon(x, 0, path, {
			type = kind, name = name, clicked = toolbar.actions[name], mouseOver = topMenuMouseOver,
		})
		x = x + layout.iconSize
	end
	return x
end

local function createHighlighter()
	local size = layout.iconSize
	toolbar.selected = guiCreateStaticImage(0, 0, size, size, "client/images/select.png", false)
	guiSetVisible(toolbar.selected, false)
	toolbar.selectedShadow = guiCreateLabel(0, 0, GUIState.screenX, 16, "", false)
	toolbar.selectedText = guiCreateLabel(0, 0, GUIState.screenX, 16, "", false)
	toolbar.selectedResourceShadow = guiCreateLabel(0, 0, GUIState.screenX, 16, "", false)
	toolbar.selectedResourceText = guiCreateLabel(0, 0, GUIState.screenX, 16, "", false)
	guiLabelSetColor(toolbar.selectedResourceText, 200, 25, 25)
	guiLabelSetColor(toolbar.selectedText, 255, 255, 255)
	guiLabelSetColor(toolbar.selectedResourceShadow, 0, 0, 0)
	guiLabelSetColor(toolbar.selectedShadow, 0, 0, 0)
end

local function destroyLayout()
	toolbar.currentButton = false
	toolbar.isCurrentButtonElement = false
	for icon in pairs(toolbar.icons) do
		toolbar.icons[icon] = nil
		toolbar.elementIcons[icon] = nil
		destroyElement(icon)
	end
	for _, key in ipairs({"selected", "selectedShadow", "selectedText", "selectedResourceShadow", "selectedResourceText"}) do
		destroyElement(toolbar[key])
		toolbar[key] = nil
	end
end

function toolbar.rebuild()
	if toolbar.selected then destroyLayout() end
	local gap = layout.iconSize / 2
	local width = (#primary + #secondary) * layout.iconSize + gap
	local x = toolbar.offset(layout.topMenuAlign, width)
	x = addGroup(primary, "menuButtons", "", x)
	addGroup(secondary, "secondMenuButtons", "second/", x + gap)
	createHighlighter()
	toolbar.refreshElements()
	setHUDAlpha(toolbar.alpha)
	setGUIShowing(toolbar.visible and not getElementData(localPlayer, "waitingToStart"))
end
