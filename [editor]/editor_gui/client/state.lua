-- Shared GUI state. Keep the tables referenced by local aliases stable.
GUIState = {
	soundEnabled = true,
	layout = {iconSize = 48, topMenuAlign = "center", elementIconsAlign = "left"},
	toolbar = {
		icons = {}, actions = {}, elementIcons = {},
		visible = true, alpha = 1, currentButton = false, isCurrentButtonElement = false,
	},
	definitions = {elements = {}, dialog = {}},
	options = {},
	properties = {},
	map = {controls = {}, rows = {}, settings = {}},
	browser = {
		gui = {},
		preview = {x = 100, y = 100, z = 15000},
		look = {distance = 4},
	},
	currentElements = {gui = {}, ignored = {}, results = {}, types = {}},
	tutorial = {flags = {}},
	vehicles = {},
}

GUIState.screenX, GUIState.screenY = guiGetScreenSize()
