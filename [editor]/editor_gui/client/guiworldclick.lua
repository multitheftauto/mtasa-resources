addEvent "onClientGUIMouseDown"
addEvent "onClientGUIWorldClick"
local pressed = {}

addEventHandler("onClientClick", root, function(button, state, x, y, worldX, worldY, worldZ, clicked)
	local target
	if state == "down" then
		target = guiGetMouseOverElement()
		pressed[button] = target
	else
		target = pressed[button]
		pressed[button] = nil
	end
	if isElement(target) then
		triggerEvent("onClientGUIMouseDown", target, button, state, x, y)
	end
	-- The button handler can destroy the control before the world click.
	triggerEvent("onClientGUIWorldClick", isElement(target) and target or root,
		button, state, x, y, worldX, worldY, worldZ, clicked)
end)

addEventHandler("onClientMTAFocusChange", root, function()
	pressed = {}
end)

function setWorldClickEnabled ( bool )
	return editor_main.setWorldClickEnabled ( bool )
end
