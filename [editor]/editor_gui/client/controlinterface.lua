-- GUI actions only use key-down. During suspension, browser and test
-- shortcuts use a separate event so normal editor bindings stay untouched.
local temporary

local function controlEvent(control)
	return "editor:control:" .. control .. (temporary and ":suspended" or ":down")
end

function bindControl(control, state, handler)
	if state ~= "down" then return false end
	local event = controlEvent(control)
	removeEventHandler(event, localPlayer, handler)
	if not addEventHandler(event, localPlayer, handler, false) then return false end
	if temporary then
		temporary[event] = temporary[event] or {}
		temporary[event][handler] = true
	end
	return true
end

function unbindControl(control, state, handler)
	if state ~= "down" then return false end
	local event = controlEvent(control)
	if temporary and temporary[event] then temporary[event][handler] = nil end
	return removeEventHandler(event, localPlayer, handler)
end

addEventHandler("onEditorSuspended", root, function()
	temporary = temporary or {}
end)

addEventHandler("onEditorResumed", root, function()
	if not temporary then return end
	for event, handlers in pairs(temporary) do
		for handler in pairs(handlers) do removeEventHandler(event, localPlayer, handler) end
	end
	temporary = nil
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
	GUIState.controls = exports.editor_main:getControls()
	bindControl("toggle_gui_display", "down", toggleHUDShowing)
	bindControl("edf_prev", "down", scrollEDF)
	bindControl("edf_next", "down", scrollEDF)
	createTutorial()
end)
