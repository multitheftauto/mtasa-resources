local toolbar = GUIState.toolbar
local layout = GUIState.layout

local function placeLabel(label, shadow, text, x, y, width, align)
	guiSetText(label, text)
	guiSetText(shadow, text)
	local length = guiLabelGetTextExtent(label)
	if align == "right" then
		x = x + width - length
	elseif align ~= "left" then
		x = x + (width - length) / 2
	end
	guiSetPosition(label, x, y, false)
	guiSetPosition(shadow, x + 1, y + 1, false)
	guiSetSize(label, length, 16, false)
	guiSetSize(shadow, length, 16, false)
end

function setSelectedResourceText(text)
	local y = GUIState.screenY - layout.iconSize - 37
	placeLabel(toolbar.selectedResourceText, toolbar.selectedResourceShadow, text, 5, y,
		GUIState.screenX - 10, layout.elementIconsAlign)
	guiSetVisible(toolbar.selected, false)
	guiSetText(toolbar.selectedText, "")
	guiSetText(toolbar.selectedShadow, "")
end

function hideHighlighter()
	if not toolbar.currentButton and not toolbar.isCurrentButtonElement then return end
	toolbar.currentButton = false
	toolbar.isCurrentButtonElement = false
	toolbar.updateResourceLabel(false)
end

function showHighlighter(icon)
	local item = toolbar.icons[icon]
	if not item or icon == toolbar.currentButton then return end
	playEditorSound(42)
	toolbar.currentButton = icon
	local element = item.resource ~= nil
	if element ~= toolbar.isCurrentButtonElement then
		toolbar.isCurrentButtonElement = element
		toolbar.updateResourceLabel(element)
	end
	local x, y = guiGetPosition(icon, false)
	local align = element and layout.elementIconsAlign or layout.topMenuAlign
	local textY = element and y - 20 or y + layout.iconSize + 2
	placeLabel(toolbar.selectedText, toolbar.selectedShadow, item.labelName or item.label or item.name,
		align == "left" and x + 2 or x, textY, layout.iconSize, align)
	guiSetVisible(toolbar.selected, true)
	guiSetPosition(toolbar.selected, x, y, false)
	guiMoveToBack(toolbar.selected)
end
