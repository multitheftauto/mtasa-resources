-- Each tab has two columns. Add a row to create a control and persist its value.
-- A boolean default creates a checkbox, min/max a slider, and rows a dropdown.
-- Keep XML names stable so existing settings.xml files continue to work.
local alignments = {"left", "right", "center"}

Options = {
	tabs = {
		{title = "General",
			{
				{name = "iconSize", xml = "icon_size", default = "medium", label = "Icon size:", rows = {"small", "medium", "large"}},
				{name = "topAlign", xml = "alignment_topmenu", default = "center", label = "Control panel alignment:", rows = alignments},
				{name = "bottomAlign", xml = "alignment_bottommenu", default = "left", label = "Creation panel alignment:", rows = alignments},
				{name = "tutorialOnStart", xml = "tutorial_on_start", default = true, label = "Query for tutorial on start"},
				{name = "enableBox", xml = "enablebox", default = true, label = "Enable Bounding Box"},
				{name = "enableHoverBoundingBox", xml = "enablehoverboundingbox", default = false, label = "Show bounding box on hover"},
				{name = "enableXYZlines", xml = "enablexyzlines", default = true, label = "Enable XYZ Lines"},
			},
			{
				{name = "precisionLevel", xml = "precisionlevel", default = "0.1", label = "Position Snap Level:", rows = {"10", "5", "2", "1", "0.1", "0.01", "0.001", "0.0001"}, numeric = true},
				{name = "precisionRotLevel", xml = "precisionrotlevel", default = "30", label = "Rotation Snap Level:", rows = {"180", "90", "45", "30", "20", "10", "5", "1"}, numeric = true},
				{name = "elemScalingSnap", xml = "elemscalingsnap", default = "0.0001", label = "Scaling Snap Level:", rows = {"1", "0.1", "0.01", "0.001", "0.0001"}, numeric = true},
				{name = "enablePrecisionSnap", xml = "enableprecisionsnap", default = true, label = "Enable Snap - Precise Position"},
				{name = "enablePrecisionRotation", xml = "enableprecisionrotation", default = false, label = "Enable Snap - Precise Rotation"},
				{name = "showBlips", xml = "show_blips", default = true, label = "Show map blips in 3D"},
				{name = "enableColPatch", xml = "enablecolpatch", default = false, label = "Enable collision patches"},
				{name = "enableRotPatch", xml = "enablerotpatch", default = true, label = "Enable rotation patches"},
			},
		},
		{title = "Camera",
			{
				{name = "normalMove", xml = "camera_normal_speed", default = 2, label = "Normal camera move speed:", min = 1, max = 6, freecam = "normalMaxSpeed"},
				{name = "fastMove", xml = "camera_max_speed", default = 12, label = "Fast camera move speed:", min = 7, max = 16, freecam = "fastMaxSpeed"},
				{name = "slowMove", xml = "camera_min_speed", default = 0.2, label = "Slow camera move speed:", min = 0.1, max = 0.8, freecam = "slowMaxSpeed"},
				{name = "mouseSensitivity", xml = "camera_look_sensitivity", default = 0.73, label = "Look sensitivity:", min = 0.01, max = 1.3, freecam = "mouseSensitivity"},
			},
			{
				{name = "fov", xml = "fov", default = dxGetStatus().SettingFOV or 70, label = "Field of View:", min = 70, max = 90, freecam = "fov"},
				{name = "smoothCamMove", xml = "camera_smooth_movement", default = true, label = "Smooth Camera movement", freecam = "smoothMovement"},
				{name = "invertMouseLook", xml = "invert_mouse_look", default = false, label = "Invert mouse look", freecam = "invertMouseLook"},
			},
		},
		{title = "Movement",
			{
				{name = "normalElemMove", xml = "movement_normal_speed", default = 0.25, label = "Normal element movement speed:", min = 0.075, max = 0.5},
				{name = "fastElemMove", xml = "movement_max_speed", default = 1.57, label = "Fast element movement speed:", min = 0.75, max = 4},
				{name = "slowElemMove", xml = "movement_min_speed", default = 0.025, label = "Slow element movement speed:", min = 0.001, max = 0.05},
				{name = "lockToAxes", xml = "movement_lock_to_axes", default = false, label = "Lock movement to axes"},
			},
			{
				{name = "normalElemRotate", xml = "rotate_normal_speed", default = 2, label = "Normal element rotation speed:", min = 0.75, max = 4},
				{name = "fastElemRotate", xml = "rotate_fast_speed", default = 10, label = "Fast element rotation speed:", min = 7, max = 18},
				{name = "slowElemRotate", xml = "rotate_slow_speed", default = 0.25, label = "Slow element rotation speed:", min = 0.01, max = 0.5},
			},
		},
		{title = "Multi-select",
			{
				{name = "multiSelectHelp", xml = "multiselect_help", default = "Full", label = "Help panel:", rows = {"Full", "Compact", "Off"}},
			},
			{
				{name = "multiSelectPivot", xml = "multiselect_pivot", default = "Centre", label = "Default rotation pivot:", rows = {"Centre", "Primary", "Individual"}},
			},
		},
		{title = "Sounds",
			{
				{name = "enableSounds", xml = "enablesounds", default = true, label = "Enable Sounds"},
				{name = "disableWindSound", xml = "disable_wind_sound", default = false, label = "Disable wind sound"},
				{name = "disableWaterSound", xml = "disable_water_sound", default = false, label = "Disable water + random gunshots"},
			},
			{},
		},
		{title = "Advanced",
			{
				{name = "showColShapes", xml = "show_colshapes", default = true, label = "Show collision shapes in 3D"},
				{name = "showRadarAreas", xml = "show_radar_areas", default = true, label = "Show radar areas in 3D"},
				{name = "randomizeRotation", xml = "enablerandomrot", default = false, label = "Randomize rotation on element creation"},
				{name = "randomizeRotationAxis", xml = "randomizerotaxis", default = "XYZ", label = "Rotation axes:", rows = {"X", "Y", "Z", "XY", "XZ", "YZ", "XYZ"}},
			},
			{
				{name = "normalElemScale", xml = "scaling_normal_speed", default = 0.1, label = "Normal element scaling speed:", min = 0.01, max = 0.5},
				{name = "fastElemScale", xml = "scaling_fast_speed", default = 1, label = "Fast element scaling speed:", min = 0.5, max = 2},
				{name = "slowElemScale", xml = "scaling_slow_speed", default = 0.01, label = "Slow element scaling speed:", min = 0.001, max = 0.05},
			},
		},
	},
	-- This checkbox lives in the Current Elements browser.
	definitions = {autosnap = {xml = "currentbrowser_autosnap", default = true}},
}

for _, tab in ipairs(Options.tabs) do
	for _, column in ipairs(tab) do
		for _, option in ipairs(column) do
			Options.definitions[option.name] = option
		end
	end
end
