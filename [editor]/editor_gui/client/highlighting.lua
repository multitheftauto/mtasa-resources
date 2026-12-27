local iconData = GUIState.toolbar.icons
local toolbar = GUIState.toolbar
local screenX, screenY = GUIState.screenX, GUIState.screenY

--this script does most of the work where a highlighter appears when you mouse over an icon
local textOffsetY = 2
local textOffsetX = 5
local resourceTextOffsetY = 37
local resourceTextOffsetX = 5

function showHighlighter( source )
	if source == toolbar.currentButton then return end
	if iconData[source] == nil then return end
	if toolbar.currentButton ~= source then playEditorSound ( 42 ) toolbar.currentButton = source end
	iconData[source]["mouseOver"]( source )
end

function hideHighlighter()
	if toolbar.currentButton == false then return end
	toolbar.isCurrentButtonElement = false
	setSelectedText ( 0, 0, "" )
	guiSetVisible ( toolbar.selected, false )
	toolbar.currentButton = false
	local resourceText = guiGetText ( toolbar.selectedResourceText )
	if ( string.find( resourceText, "%)", -1) ) and ( string.find( resourceText, "%(", -29) ) then--this check should not be required, but just in case
		setSelectedResourceText ( string.sub ( resourceText, 1, -31 ) )
	end
end

function topMenuMouseOver ( source )
	toolbar.isCurrentButtonElement = false
	local name = iconData[source]["name"]
	local iconX, iconY = guiGetPosition ( source, false )
	local textY = iconY + GUIState.layout.iconSize + textOffsetY
	setSelectedText ( iconX, textY, name, GUIState.layout.topMenuAlign )
	guiSetVisible ( toolbar.selected, true )
	guiSetPosition ( toolbar.selected, iconX, iconY, false )
	guiMoveToBack ( toolbar.selected )
---------------------------------------------------------------------------------------------------
end

function elementIconsMouseOver ( source )
	toolbar.isCurrentButtonElement = true
	local resourceText = guiGetText ( toolbar.selectedResourceText )
	if ( not string.find( resourceText, "%)", -1) ) and ( not string.find( resourceText, "%(", -29) ) then--this check should not be required, but just in case
		setSelectedResourceText ( resourceText.." (Scroll to change definition)" )
	end
	local name = toolbar.elementIcons[source]["name"]
	if toolbar.elementIcons[source]["labelName"] ~= nil then name = toolbar.elementIcons[source]["labelName"] end
	local iconX, iconY = guiGetPosition ( source, false )
	local textY = iconY - 20
	setSelectedText ( iconX, textY, name, GUIState.layout.elementIconsAlign )
	guiSetVisible ( toolbar.selected, true )
	guiSetPosition ( toolbar.selected, iconX, iconY, false )
	guiMoveToBack ( toolbar.selected )
end

function setSelectedText ( x, y, text, align )
	guiSetText ( toolbar.selectedText, text )
	guiSetText ( toolbar.selectedShadow, text )
	--
	local textX
	local length = guiLabelGetTextExtent ( toolbar.selectedText )
	if align == "left" then
		textX = x + 2
	elseif align == "right" then
		textX = x - length + GUIState.layout.iconSize
	else
		textX = x - ((length - GUIState.layout.iconSize)/2)
	end
	guiSetPosition ( toolbar.selectedText, textX, y, false )
	guiSetPosition ( toolbar.selectedShadow, textX  + 1, y + 1, false )
	guiSetSize ( toolbar.selectedText, length, 16, false )
	guiSetSize ( toolbar.selectedShadow, length, 16, false )
end

function setSelectedResourceText ( text )
	guiSetText ( toolbar.selectedResourceText, text )
	guiSetText ( toolbar.selectedResourceShadow, text )
	guiSetVisible ( toolbar.selected, false )
	local textX
	local y = screenY - GUIState.layout.iconSize - resourceTextOffsetY
	local length = guiLabelGetTextExtent ( toolbar.selectedResourceText )
	local align = GUIState.layout.elementIconsAlign
	if align == "left" then
		textX = resourceTextOffsetX
	elseif align == "right" then
		textX = screenX - resourceTextOffsetX - length
	else
		textX = (screenX/2) - (length/2)
	end
	guiSetPosition ( toolbar.selectedResourceText, textX, y, false )
	guiSetPosition ( toolbar.selectedResourceShadow, textX  + 1, y + 1, false )
	guiSetSize ( toolbar.selectedResourceText, length, 16, false )
	guiSetSize ( toolbar.selectedResourceShadow, length, 16, false )
	setSelectedText ( 0.5, 0.5, "" )
end
