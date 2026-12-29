local editorElements = {}

function isEditorElement(element)
	return isElement(element) and editorElements[element] == true
end

function registerEditorElements(...)
	for i = 1, select("#", ...) do
		local element = select(i, ...)
		if isElement(element) then editorElements[element] = true end
	end
end

addEventHandler("onClientElementDestroy", root, function()
	editorElements[source] = nil
end)
