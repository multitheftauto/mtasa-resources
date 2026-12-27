function playEditorSound(sound)
	if not GUIState.soundEnabled then return false end
	return playSoundFrontEnd(sound)
end

-- Accept both (x, y, width, height, text, relative, parent) and
-- (x, y, text, relative, parent) used by the map settings dialog.
function guiCreateMinimalLabel(x, y, width, height, text, relative, parent)
	if type(width) == "string" then
		text, relative, parent = width, height, text
		width, height = GUIState.screenX, GUIState.screenY
	end
	local label = guiCreateLabel(x, y, width, height, text, relative, parent)
	guiSetSize(label, guiLabelGetTextExtent(label), 16, false)
	return label
end

function GUIState.findKey(items, value)
	for key, item in pairs(items) do
		if item == value then return key end
	end
	return false
end
