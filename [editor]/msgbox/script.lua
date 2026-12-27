-- Legacy API. Use the dialogs resource for new message boxes.
local validTypes = {warning = true, question = true, error = true, info = true}
local buttonPositions = {{99}, {48.5, 149.5}, {10, 100, 190}}
local width, height = 280, 135

local function invalid(field)
	outputDebugString("guiShowMessageBox - Invalid '" .. field .. "' specified.", 0)
	return false
end

-- Returns up to three buttons for callers to attach their own click handlers.
function guiShowMessageBox(message, boxType, title, forceShowing, button1, button2, button3)
	if type(message) ~= "string" then return invalid("message") end
	if not validTypes[boxType] then return invalid("type") end
	if type(title) ~= "string" then return invalid("title") end

	local labels = {button1, button2, button3}
	local count = 0
	while type(labels[count + 1]) == "string" do count = count + 1 end
	if count == 0 then labels[1], count = "OK", 1 end

	local cover
	if forceShowing then
		cover = guiCreateButton(0, 0, 1, 1, "", true)
		guiSetAlpha(cover, 0)
	end
	local screenX, screenY = guiGetScreenSize()
	local form = guiCreateWindow((screenX - width) / 2, (screenY - height) / 2, width, height, title, false)
	guiWindowSetSizable(form, false)
	guiCreateStaticImage(15, 28, 42, 42, "images/" .. boxType .. ".png", false, form)
	local label = guiCreateLabel(76, 35, 190, 65, message, false, form)
	guiLabelSetHorizontalAlign(label, "left", true)
	if cover then
		addEventHandler("onClientGUIClick", cover, function() guiBringToFront(form) end, false)
	end

	local function close()
		guiSetVisible(form, false)
		destroyElement(form)
		if cover then destroyElement(cover) end
	end

	local buttons = {}
	for i, x in ipairs(buttonPositions[count]) do
		buttons[i] = guiCreateButton(x, 104, 84, 23, labels[i], false, form)
		addEventHandler("onClientGUIClick", buttons[i], close, false)
	end
	outputDebugString("This resource is deprecated as the new 'dialogs' resource replaces it.", 2)
	return buttons[1], buttons[2], buttons[3]
end
