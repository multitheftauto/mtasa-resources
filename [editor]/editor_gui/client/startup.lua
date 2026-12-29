local function initialize(name, create)
	local started = getTickCount()
	create()
	outputConsole(name .. "() : " .. (getTickCount() - started))
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	outputConsole("GUI load time measures (ms):")
	initialize("createWorldDetector", createWorldDetector)
	initialize("createCurrentBrowser", createCurrentBrowser)
	initialize("createOptionsDialog", createOptionsDialog)
	initialize("createLocationsMenu", createLocationsMenu)
	initialize("createElementBrowser", createElementBrowser)
	initialize("createMapSettings", createMapSettings)
	initialize("createDefinitionsDialog", createDefinitionsDialog)
	initialize("createLoadDialog", createLoadDialog)
	initialize("createSaveDialog", createSaveDialog)
	initialize("toolbar.rebuild", GUIState.toolbar.rebuild)
	initialize("createTestDialog", createTestDialog)
	initialize("createPropertiesBox", createPropertiesBox)
	GUIState.ready = true
	welcomeUser()
	setHUDAlpha(0.2)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if GUIState.browser.session then GUIState.browser.close() end
	guiSetInputEnabled(false)
end)
