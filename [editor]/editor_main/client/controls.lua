local thisResource = getThisResource()

local defaultControls = {

{	name="toggle_cursor",			key ="f",				friendlyName="Toggle Cursor"					},
{	name="select_target_keyboard",	key ="mouse1",			friendlyName="Select (Keyboard Mode)"			},
{	name="select_target_mouse",		key ="mouse2",			friendlyName="Select (Mouse Mode)"				},
{	name="quick_rotate_increase",	key ="mouse_wheel_up",	friendlyName="+Z / Yaw (Rotate Modifier)"		},
{	name="quick_rotate_decrease",	key ="mouse_wheel_down",friendlyName="-Z / Yaw (Rotate Modifier)"		},
{	name="zoom_in",					key ="mouse_wheel_down",friendlyName="Increase Select Distance"			},
{	name="zoom_out",				key ="mouse_wheel_up",	friendlyName="Decrease Select Distance"			},
{	name="mod_fast_speed",			key ="lshift",			friendlyName="Fast speed Modifier"				},
{	name="mod_slow_speed",			key ="lalt",			friendlyName="Slow speed Modifier"				},
{	name="mod_rotate",				key ="lctrl",			friendlyName="Rotate Modifier World Space"		},
{	name="mod_rotate_local",		key ="rctrl",			friendlyName="Rotate Modifier Local Space"		},
{	name="high_sensitivity_mode",	key ="e",				friendlyName="High Sensitivity Mode"				},
{	name="local_move_space_mode",	key ="v",				friendlyName="Local Move Space Mode"			},
{	name="element_move_right",		key ="arrow_r",			friendlyName="Move Element Right / Yaw"			},
{	name="element_move_left",		key ="arrow_l",			friendlyName="Move Element Left / Yaw"			},
{	name="element_move_forward",	key ="arrow_u",			friendlyName="Move Element Forward / Pitch"		},
{	name="element_move_backward",	key ="arrow_d",			friendlyName="Move Element Backward / Pitch"	},
{	name="element_move_upwards",	key ="pgup",			friendlyName="Move Element Upwards / Roll"		},
{	name="element_move_downwards",	key ="pgdn",			friendlyName="Move Element Downwards / Roll"	},
{	name="element_scale_up", 		key ="num_add",			friendlyName="Scale Element Up"					},
{	name="element_scale_down", 		key ="num_sub", 		friendlyName="Scale Element Down"				},
{	name="camera_move_forwards",	key ="w",				friendlyName="Camera forwards"					},
{	name="camera_move_backwards",	key ="s",				friendlyName="Camera backwards"					},
{	name="camera_move_left",		key ="a",				friendlyName="Camera strafe left"				},
{	name="camera_move_right",		key ="d",				friendlyName="Camera strafe right"				},
{	name="toggle_gui_display",		key ="F4",				friendlyName="Toggle GUI Display"				},
{	name="reset_rotation",			key ="r",				friendlyName="Reset Rotation (Rotate Modifier)"	},
{	name="multi_select_modifier",	key ="lctrl",			friendlyName="Multi-select Modifier"			},
{	name="multi_select_alt",		key ="rctrl",			friendlyName="Multi-select Modifier (Secondary)"	},
{	name="cancel_group",			key ="backspace",		friendlyName="Cancel Multi-select Changes"		},
{	name="clone_drop_alt",			key ="rshift",			friendlyName="Clone Drop Modifier (Secondary)"	},
{	name="clone_drop_modifier",		key ="lshift",			friendlyName="Clone Drop Modifier"				},
{	name="clone_selected_element",	key ="c",				friendlyName="Clone Selected Element"			},
{	name="pickup_selected_element",	key ="F2",				friendlyName="Pickup selected element"			},
{	name="drop_selected_element",	key ="space",			friendlyName="Drop Selected Element"			},
{	name="destroy_selected_element",key ="delete",			friendlyName="Destroy element"					},
{	name="history_modifier",		key ="lctrl",			friendlyName="Undo/Redo Modifier"				},
{	name="history_alt",				key ="rctrl",			friendlyName="Undo/Redo Modifier (Secondary)"		},
{	name="undo",					key ="z",				friendlyName="Undo"								},
{	name="redo",					key ="y",				friendlyName="Redo"								},
{	name="toggle_group_pivot",		key ="p",				friendlyName="Toggle Group Pivot"				},
{	name="properties_toggle",		key ="F3",				friendlyName="Show Properties Box"				},
{	name="edf_next",				key ="mouse_wheel_up",	friendlyName="EDF Next resource"				},
{	name="edf_prev",				key ="mouse_wheel_down",friendlyName="EDF Prev resource"				},
{	name="currentelements_toggle",	key ="F7",				friendlyName="Toggle Current Elements"			},
{	name="currentelements_up",		key ="num_8",			friendlyName="Current Elements Up"				},
{	name="currentelements_down",	key ="num_2",			friendlyName="Current Elements Down"			},
{	name="browser_up",				key ="arrow_u",			friendlyName="Model Browser Up"					},
{	name="browser_down",			key ="arrow_d",			friendlyName="Model Browser Down"				},
{	name="browser_confirm",			key ="enter",			friendlyName="Model Browser Confirm"			},
{	name="browser_zoom_in",			key ="mouse_wheel_up",	friendlyName="Model Browser Zoom In"			},
{	name="browser_zoom_out",		key ="mouse_wheel_down",friendlyName="Model Browser Zoom Out"			},
{	name="toggle_test",				key ="F5",				friendlyName="Toggle test mode"					},
{	name="toggle_basictest",		key ="F6",				friendlyName="Toggle basic test mode"			},
{	name="lock_selected_element",		key ="l",				friendlyName="Lock/Unlock Selected Element"			},

}
local commandNames = {}
EditorState.controls = {}
for i,control in ipairs(defaultControls) do
	EditorState.controls[control.name] = control.key
	commandNames[control.name] = control.friendlyName
end

function EditorState.boundKey(control)
	return getKeyBoundToCommand(commandNames[control])
end

function getControls(live)
	if not live then return EditorState.controls end
	local keys = {}
	for control in pairs(commandNames) do
		keys[control] = EditorState.boundKey(control) or "-"
	end
	return keys
end

-- Cursor clicks and Current Elements can arrive while command events are suspended.
function EditorState.modifierDown(name)
	local key = EditorState.boundKey(name .. "_modifier")
	local secondary = EditorState.boundKey(name .. "_alt")
	return (key and getKeyState(key)) or (secondary and getKeyState(secondary)) or false
end

function isMultiSelectDown()
	return EditorState.modifierDown("multi_select")
end

addEvent("onControlPressed")
addEvent("onEditorSuspended")
addEvent("onEditorResumed")

local pressed = {}
local suspended = false
local commands = {}

function getCommandState(control)
	return pressed[control]
end

-- MTA owns the callbacks in their original resource. Both resources subscribe
-- to the same control events without copying Lua functions between VMs.
local function controlEvent(control, state)
	return "editor:control:" .. control .. ":" .. state
end

local function changeBinding(change, control, state, handler)
	if not EditorState.controls[control] or type(handler) ~= "function" then return false end
	if state == "both" then
		change(controlEvent(control, "down"), localPlayer, handler)
		change(controlEvent(control, "up"), localPlayer, handler)
	elseif state == "down" or state == "up" then
		change(controlEvent(control, state), localPlayer, handler)
	else
		return false
	end
	return true
end

local function bindOnce(event, player, handler)
	-- Re-entering camera mode can request the same binding again.
	removeEventHandler(event, player, handler)
	addEventHandler(event, player, handler, false)
end

function bindControl(control, state, handler)
	return changeBinding(bindOnce, control, state, handler)
end

function unbindControl(control, state, handler)
	return changeBinding(removeEventHandler, control, state, handler)
end

for control in pairs(EditorState.controls) do
	addEvent(controlEvent(control, "down"))
	addEvent(controlEvent(control, "up"))
	addEvent(controlEvent(control, "suspended"))
end

local blocked = false
local function blockMTAControls(_, state)
	local down = state == "down" and not suspended
	if down == blocked then return end
	blocked = down
	toggleAllControls(not down, false, true)
end

local function resetInput()
	pressed = {}
	blockMTAControls(nil, "up")
end
addEventHandler("onClientMTAFocusChange", root, resetInput)
addEventHandler("onClientResourceStop", resourceRoot, resetInput)
addEventHandler("onEditorSuspended", root, function()
	suspended = true
	resetInput()
end)
addEventHandler("onEditorResumed", root, function() suspended = false end)

addEventHandler("onControlPressed", root, function(control, state)
	if not EditorState.controls[control] or (state ~= "down" and state ~= "up") then return end
	if not suspended then pressed[control] = state == "down" end
	if suspended and state == "up" then return end
	triggerEvent(controlEvent(control, suspended and "suspended" or state), localPlayer, control, state)
end)

local function parseControls(command, keyState)
	triggerEvent("onControlPressed", localPlayer, commands[command], keyState or "down")
end

function processControls()
	for _, control in ipairs(defaultControls) do
		local key = EditorState.controls[control.name]
		commands[control.friendlyName] = control.name
		addCommandHandler(control.friendlyName, parseControls)
		bindKey(key, "down", control.friendlyName)
		bindKey(key, "up", control.friendlyName, "up")
	end
end

addEventHandler("onClientResourceStart", root,
	function (resource)
		if resource == thisResource then
			bindKey("lctrl", "both", blockMTAControls)
			processControls()
		end
		local camera = getResourceFromName("freecam")
		if (resource == camera or resource == thisResource) and camera and getResourceState(camera) == "running" then
			freecam.setFreecamOption("key_fastMove", EditorState.controls.mod_fast_speed)
			freecam.setFreecamOption("key_slowMove", EditorState.controls.mod_slow_speed)
			freecam.setFreecamOption("key_forward", EditorState.controls.camera_move_forwards)
			freecam.setFreecamOption("key_backward", EditorState.controls.camera_move_backwards)
			freecam.setFreecamOption("key_left", EditorState.controls.camera_move_left)
			freecam.setFreecamOption("key_right", EditorState.controls.camera_move_right)
			if resource == camera and EditorState.mode == EditorState.CAMERA_MODE and not EditorState.suspended then
				freecam.setFreecamEnabled()
			end
		end
	end, true, "low"
)
