local resourceElementDefinitions = GUIState.definitions.elements
local iconData = GUIState.toolbar.icons
local topMenuClicked = GUIState.toolbar.actions
local toolbar = GUIState.toolbar

local mainRes = getResourceFromName"editor_main"

-- The highlighter redirects clicks to the toolbar icon underneath it.
function buttonClicked(mouseButton, state)
	local icon = toolbar.currentButton
	if state ~= "up" or not icon or source ~= guiGetMouseOverElement() then return end
	local tutorial = GUIState.tutorial
	if tutorial.block and (icon ~= tutorial.block or mouseButton ~= "left") then return end
	local item = iconData[icon]
	playEditorSound(41)
	if item.name == "save" or item.name == "save as" then exports.editor_main:dropElement() end
	item.clicked(icon, mouseButton)
	if tutorial.block then tutorial.advance(item.name) end
end

---This is for when one of the element icons is clicked
function elementIcons_Clicked ( source, mouseButton )
	if mouseButton == "left" then
		local elementType = toolbar.elementIcons[source]["elementName"]
		local resourceName = toolbar.elementIcons[source]["resource"]
		--triggerServerEvent ( "edfCreateElement", root, elementType, resourceName )
		local shortcut = resourceElementDefinitions[resourceName][elementType].shortcut -- E.g. immediately open model browser
		call(getResourceFromName("editor_main"),"doCreateElement", elementType, resourceName, false, true, shortcut )
	elseif mouseButton == "middle" then
		local elementType = toolbar.elementIcons[source]["elementName"]
		local resourceName = toolbar.elementIcons[source]["resource"]
		--triggerServerEvent ( "edfCreateElement", root, elementType, resourceName )
		call(getResourceFromName("editor_main"),"doCreateElement", elementType, resourceName )
	elseif mouseButton == "right" then
		local showing = isCurrentBrowserShowing()
		if not showing then
			local elementType = toolbar.elementIcons[source]["elementName"]
			local resourceName = toolbar.elementIcons[source]["resource"]
			showCurrentBrowser ( false, false, elementType, resourceName )
		else
			closeCurrentBrowser()
		end
	end
end

function newCallback(callbackResult)
	if callbackResult == "YES" then
		editor_main.newResource()
	end

	guiSetInputEnabled(false)
end

--These are individual functions for each topmenu button
function topMenuClicked.new ()
	editor_main.dropElement ()
	guiSetInputEnabled(true)
	exports.dialogs:messageBox("New", "Are you sure you want to create a new map? Any unsaved data will be lost.", "newCallback", "QUESTION", "YESNO")
end

function topMenuClicked.open ()
	editor_main.dropElement ()
	triggerServerEvent ( "loadsave_getResources", localPlayer, "open" )
end

function topMenuClicked.save ()
	triggerServerEvent ( "quickSaveResource", localPlayer )
end

function topMenuClicked.options ()
	Options.open()
end

function topMenuClicked.locations()
	guiSetInputEnabled ( true )
	guiSetVisible ( GUIState.locationsWindow, true )
end

function topMenuClicked.undo ()
	if ( editor_main.getSelectedElement() ) then playEditorSound(32) return end
	triggerServerEvent ( "doUndo", localPlayer )
end

function topMenuClicked.redo ()
	if ( editor_main.getSelectedElement() ) then playEditorSound(32) return end
	triggerServerEvent ( "doRedo", localPlayer )
end


function topMenuClicked.test ()
	testShowDialog()
end

topMenuClicked["map settings"] = function()
	showMapSettings()
end

topMenuClicked["current elements"] = function ()
	local showing = isCurrentBrowserShowing()
	if not showing then
		showCurrentBrowser ()
	else
		closeCurrentBrowser()
	end
end

topMenuClicked.definitions = function()
	showDefinitionsDialog()
end

topMenuClicked["save as"] = function ()
	triggerServerEvent ( "loadsave_getResources", localPlayer, "saveAs" )
end
