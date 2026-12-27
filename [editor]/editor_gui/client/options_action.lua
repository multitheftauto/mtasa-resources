local iconSizes = {small = 32, medium = 48, large = 64}

local function applyCamera()
	for name, option in pairs(Options.definitions) do
		if option.freecam then
			freecam.setFreecamOption(option.freecam, sx_getOptionData(name))
		end
	end
end

addEventHandler("onClientResourceStart", root, function(resource)
	if resource == getResourceFromName("freecam") and dialog.window then
		applyCamera()
	end
end)

local function applyLayout(values, refresh)
	local size = iconSizes[values.iconSize]
	local changed = size ~= guiConfig.iconSize or values.topAlign ~= guiConfig.topMenuAlign
		or values.bottomAlign ~= guiConfig.elementIconsAlign
	guiConfig.iconSize = size
	guiConfig.topMenuAlign = values.topAlign
	guiConfig.elementIconsAlign = values.bottomAlign

	if refresh and changed then
		destroyAllIconGUI()
		createGUILayout()
		refreshElementIcons()
		nextEDF()
	end
end

function Options.apply(values, refresh)
	enableSound = values.enableSounds
	applyLayout(values, refresh)
	if freecam then applyCamera() end

	editor_main.setMovementOptions(
		{values.slowElemMove, values.normalElemMove, values.fastElemMove},
		{values.slowElemRotate, values.normalElemRotate, values.fastElemRotate},
		{values.slowElemScale, values.normalElemScale, values.fastElemScale},
		values.lockToAxes
	)

	local success, loaded = editor_main.toggleColPatch(values.enableColPatch)
	if not success and loaded ~= nil then
		values.enableColPatch = loaded
		dialog.enableColPatch:setValue(loaded)
	end
end
