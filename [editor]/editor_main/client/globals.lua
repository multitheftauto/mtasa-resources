thisResource = getThisResource()

-- Shared by the client scripts. Keep single-script state local to its owner.
EditorState = {
	CAMERA_MODE = 1,
	CURSOR_MODE = 2,
	MOUSE_SUBMODE = 1,
	KEYBOARD_SUBMODE = 2,

	workingInterior = 0,
	suspended = false,
	maxSelectDistance = 155,
	sensitivityMode = false,
	dragPosition = {},
}
EditorState.submode = EditorState.MOUSE_SUBMODE
