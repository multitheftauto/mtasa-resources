-- Shared across server scripts. The client has its own EditorState.
EditorState = {
	map = {
		name = false,
		testPhase = false,
		flattenedCount = 0,
	},
	definitions = {
		catalog = {}, -- Available and selected EDF resource names.
		loaded = {},
	},
	history = {
		justCreated = {},
		selected = {},
	},
	debugLoadSave = false,
}
