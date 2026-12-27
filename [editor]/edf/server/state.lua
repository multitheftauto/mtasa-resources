-- Shared by the server modules. The client maintains its own EDF state.
EDFServer = {
	definitions = {},
	representations = {},
}

addEvent("onElementPropertyChanged")
addEvent("onEDFLoad")
addEvent("onEDFUnload")
